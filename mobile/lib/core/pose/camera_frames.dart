// 相機畫面轉換與座標旋轉。
//
// 改寫自 google/flutter-mediapipe 的 gallery（Apache-2.0）：
// gallery/lib/live/camera_frame.dart、gallery/lib/live/camera_geometry.dart
// https://github.com/google/flutter-mediapipe/tree/main/gallery/lib/live
// （查閱日期 2026-12-25）。經 spike/pose_landmarker 驗證後移入正式 App，
// 另加上降取樣，讓高解析度預覽在 Android 不必整張轉換。

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation;

/// Android 轉換時的目標長邊：MediaPipe 只用 224／256 的輸入，
/// 長邊超過這個值就以整數倍降取樣，減少 Dart 主 isolate 的轉換時間。
const int kPoseInputTargetLongSide = 640;

/// 讓長邊不超過 [kPoseInputTargetLongSide] 的整數降取樣倍數（至少 1）。
int downscaleStepFor(int width, int height) {
  final longSide = width > height ? width : height;
  final step = longSide ~/ kPoseInputTargetLongSide;
  return step < 1 ? 1 : step;
}

/// YUV_420_888（BT.601 limited range）轉 RGBA。各 plane 有自己的 stride，
/// U／V 可能是 planar 或 interleaved。
///
/// [step] 大於 1 時每 [step] 個像素取一個，輸出尺寸為
/// `((width + step - 1) ~/ step) × ((height + step - 1) ~/ step)`；
/// 正規化座標不受影響。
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
  int step = 1,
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

  if (step < 1) throw ArgumentError.value(step, 'step', '至少要 1');
  validate(y, width, height, yRowStride, yPixelStride);
  validate(u, (width + 1) ~/ 2, (height + 1) ~/ 2, uvRowStride, uvPixelStride);
  validate(v, (width + 1) ~/ 2, (height + 1) ~/ 2, vRowStride, vPixelStride);
  final outWidth = (width + step - 1) ~/ step;
  final outHeight = (height + step - 1) ~/ step;
  final rgba = Uint8List(outWidth * outHeight * 4);
  int clamp(int value) => value < 0 ? 0 : (value > 255 ? 255 : value);
  var i = 0;
  for (var row = 0; row < height; row += step) {
    final yRow = row * yRowStride;
    final uRow = (row >> 1) * uvRowStride;
    final vRow = (row >> 1) * vRowStride;
    for (var col = 0; col < width; col += step) {
      final luma = 298 * (y[yRow + col * yPixelStride] - 16);
      final cb = u[uRow + (col >> 1) * uvPixelStride] - 128;
      final cr = v[vRow + (col >> 1) * vPixelStride] - 128;
      rgba[i] = clamp((luma + 409 * cr + 128) >> 8);
      rgba[i + 1] = clamp((luma - 100 * cb - 208 * cr + 128) >> 8);
      rgba[i + 2] = clamp((luma + 516 * cb + 128) >> 8);
      rgba[i + 3] = 255;
      i += 4;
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
