// 相機畫面轉換與座標旋轉。
//
// 改寫自 google/flutter-mediapipe 的 gallery（Apache-2.0）：
// gallery/lib/live/camera_frame.dart、gallery/lib/live/camera_geometry.dart
// https://github.com/google/flutter-mediapipe/tree/main/gallery/lib/live
// （查閱日期 2026-12-25）。平台改由參數傳入，方便單元測試。

import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:mediapipe_vision/mediapipe_vision.dart';

/// 把相機畫面複製成 MediaPipe 的輸入，不旋轉、不縮放。
///
/// iOS 要求 BGRA8888，直接帶 row padding 交給 MediaPipe；
/// Android 要求 YUV_420_888，在 Dart 轉成 RGBA（這段耗時會記錄在 conversionMs）。
VisionImage visionImageFromCamera(CameraImage image) {
  if (image.format.group == ImageFormatGroup.bgra8888 &&
      image.planes.length == 1) {
    final plane = image.planes.single;
    return VisionImage.fromPixels(
      pixels: plane.bytes,
      width: image.width,
      height: image.height,
      bytesPerRow: plane.bytesPerRow,
      format: VisionPixelFormat.bgra,
    );
  }
  if (image.format.group == ImageFormatGroup.yuv420 &&
      image.planes.length == 3) {
    final planes = image.planes;
    return VisionImage.fromPixels(
      pixels: yuv420ToRgba(
        width: image.width,
        height: image.height,
        y: planes[0].bytes,
        u: planes[1].bytes,
        v: planes[2].bytes,
        yRowStride: planes[0].bytesPerRow,
        uvRowStride: planes[1].bytesPerRow,
        vRowStride: planes[2].bytesPerRow,
        yPixelStride: planes[0].bytesPerPixel ?? 1,
        uvPixelStride: planes[1].bytesPerPixel ?? 1,
        vPixelStride: planes[2].bytesPerPixel ?? 1,
      ),
      width: image.width,
      height: image.height,
      format: VisionPixelFormat.rgba,
    );
  }
  throw StateError('不支援的相機格式：${image.format.group}');
}

/// YUV_420_888（BT.601 limited range）轉 RGBA。各 plane 有自己的 stride，
/// U／V 可能是 planar 或 interleaved。
Uint8List yuv420ToRgba({
  required int width,
  required int height,
  required Uint8List y,
  required Uint8List u,
  required Uint8List v,
  required int yRowStride,
  required int uvRowStride,
  required int vRowStride,
  int yPixelStride = 1,
  int uvPixelStride = 1,
  int vPixelStride = 1,
}) {
  void validate(Uint8List plane, int cols, int rows, int row, int pixel) {
    if (cols <= 0 ||
        rows <= 0 ||
        pixel <= 0 ||
        row < (cols - 1) * pixel + 1 ||
        plane.length < (rows - 1) * row + (cols - 1) * pixel + 1) {
      throw ArgumentError('YUV plane 的尺寸或 stride 不正確');
    }
  }

  validate(y, width, height, yRowStride, yPixelStride);
  validate(u, (width + 1) ~/ 2, (height + 1) ~/ 2, uvRowStride, uvPixelStride);
  validate(v, (width + 1) ~/ 2, (height + 1) ~/ 2, vRowStride, vPixelStride);
  final rgba = Uint8List(width * height * 4);
  int clamp(int value) => value < 0 ? 0 : (value > 255 ? 255 : value);
  for (var row = 0; row < height; row++) {
    final yRow = row * yRowStride;
    final uRow = (row >> 1) * uvRowStride;
    final vRow = (row >> 1) * vRowStride;
    for (var col = 0; col < width; col++) {
      final luma = 298 * (y[yRow + col * yPixelStride] - 16);
      final cb = u[uRow + (col >> 1) * uvPixelStride] - 128;
      final cr = v[vRow + (col >> 1) * vPixelStride] - 128;
      final i = (row * width + col) * 4;
      rgba[i] = clamp((luma + 409 * cr + 128) >> 8);
      rgba[i + 1] = clamp((luma - 100 * cb - 208 * cr + 128) >> 8);
      rgba[i + 2] = clamp((luma + 516 * cb + 128) >> 8);
      rgba[i + 3] = 255;
    }
  }
  return rgba;
}

/// 讓感光元件方向的畫面轉正所需的順時針角度（0／90／180／270），
/// 傳給 MediaPipe 的 rotationDegrees。
int uprightRotationDegrees({
  required TargetPlatform platform,
  required int width,
  required int height,
  required int sensorOrientation,
  required bool isFrontCamera,
  required DeviceOrientation deviceOrientation,
}) {
  if (platform == TargetPlatform.iOS) {
    final portrait =
        deviceOrientation == DeviceOrientation.portraitUp ||
        deviceOrientation == DeviceOrientation.portraitDown;
    if (!portrait || height >= width) return 0;
    return sensorOrientation == 90 || sensorOrientation == 270
        ? sensorOrientation
        : 0;
  }
  if (platform == TargetPlatform.android) {
    final deviceRotation = switch (deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final total = isFrontCamera
        ? (sensorOrientation + deviceRotation) % 360
        : (sensorOrientation - deviceRotation + 360) % 360;
    return total == 90 || total == 180 || total == 270 ? total : 0;
  }
  return 0;
}

/// 相機預覽是否左右鏡像（camera 外掛在 Android 前鏡頭會鏡像預覽）。
bool previewIsMirrored({
  required TargetPlatform platform,
  required bool isFrontCamera,
}) => platform == TargetPlatform.android && isFrontCamera;

/// MediaPipe 套用 rotationDegrees 後，結果仍以「送進去的畫面」為座標，
/// 這裡把它轉成直立、與預覽一致（含鏡像）的 0–1 座標。
(double, double) toPreviewCoordinates(
  double x,
  double y, {
  required int rotationDegrees,
  required bool mirror,
}) {
  final (ux, uy) = switch ((rotationDegrees ~/ 90) % 4) {
    1 => (1 - y, x),
    2 => (1 - x, 1 - y),
    3 => (y, 1 - x),
    _ => (x, y),
  };
  return (mirror ? 1 - ux : ux, uy);
}
