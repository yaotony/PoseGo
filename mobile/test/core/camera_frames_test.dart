import 'dart:typed_data';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/pose/camera_frames.dart';

void main() {
  group('yuv420ToRgba', () {
    test('灰階（U=V=128）轉成 R=G=B，alpha 255', () {
      final rgba = yuv420ToRgba(
        width: 2,
        height: 2,
        y: Uint8List.fromList([16, 235, 235, 16]),
        u: Uint8List.fromList([128]),
        v: Uint8List.fromList([128]),
        yRowStride: 2,
        uvRowStride: 1,
        vRowStride: 1,
      );
      expect(rgba.sublist(0, 4), [0, 0, 0, 255]);
      expect(rgba.sublist(4, 8), [255, 255, 255, 255]);
      expect(rgba.sublist(12, 16), [0, 0, 0, 255]);
    });

    test('支援 row padding 與 interleaved UV（pixelStride 2）', () {
      final rgba = yuv420ToRgba(
        width: 2,
        height: 2,
        y: Uint8List.fromList([126, 126, 0, 0, 126, 126]),
        u: Uint8List.fromList([128, 128]),
        v: Uint8List.fromList([128, 128]),
        yRowStride: 4,
        uvRowStride: 2,
        vRowStride: 2,
        uvPixelStride: 2,
        vPixelStride: 2,
      );
      expect(rgba.length, 16);
      expect(rgba[0], rgba[1]);
      expect(rgba[1], rgba[2]);
    });

    test('step 2 每隔一個像素取樣，輸出尺寸減半（無條件進位）', () {
      // 3x2：左上 Y=16（黑），其他 235（白）。
      final rgba = yuv420ToRgba(
        width: 3,
        height: 2,
        y: Uint8List.fromList([16, 235, 235, 235, 235, 235]),
        u: Uint8List.fromList([128, 128]),
        v: Uint8List.fromList([128, 128]),
        yRowStride: 3,
        uvRowStride: 2,
        vRowStride: 2,
        step: 2,
      );
      // 輸出 2x1：取第 0、2 欄的第 0 列。
      expect(rgba.length, 2 * 1 * 4);
      expect(rgba.sublist(0, 4), [0, 0, 0, 255]);
      expect(rgba.sublist(4, 8), [255, 255, 255, 255]);
    });

    test('stride 不正確或 step 小於 1 時丟出 ArgumentError', () {
      expect(
        () => yuv420ToRgba(
          width: 4,
          height: 2,
          y: Uint8List(4),
          u: Uint8List(2),
          v: Uint8List(2),
          yRowStride: 2,
          uvRowStride: 2,
          vRowStride: 2,
        ),
        throwsArgumentError,
      );
      expect(
        () => yuv420ToRgba(
          width: 2,
          height: 2,
          y: Uint8List(4),
          u: Uint8List(1),
          v: Uint8List(1),
          yRowStride: 2,
          uvRowStride: 1,
          vRowStride: 1,
          step: 0,
        ),
        throwsArgumentError,
      );
    });
  });

  test('downscaleStepFor 讓長邊不超過目標', () {
    expect(downscaleStepFor(640, 480), 1);
    expect(downscaleStepFor(1280, 720), 2);
    expect(downscaleStepFor(1920, 1080), 3);
    expect(downscaleStepFor(1080, 1920), 3);
    expect(downscaleStepFor(320, 240), 1);
  });

  group('uprightRotationDegrees', () {
    test('Android 後鏡頭直拿轉 90 度，前鏡頭轉 270 度', () {
      expect(
        uprightRotationDegrees(
          platform: TargetPlatform.android,
          width: 640,
          height: 480,
          sensorOrientation: 90,
          isFrontCamera: false,
          deviceOrientation: DeviceOrientation.portraitUp,
        ),
        90,
      );
      expect(
        uprightRotationDegrees(
          platform: TargetPlatform.android,
          width: 640,
          height: 480,
          sensorOrientation: 270,
          isFrontCamera: true,
          deviceOrientation: DeviceOrientation.portraitUp,
        ),
        270,
      );
    });

    test('iOS 已是直式的畫面不旋轉', () {
      expect(
        uprightRotationDegrees(
          platform: TargetPlatform.iOS,
          width: 480,
          height: 640,
          sensorOrientation: 90,
          isFrontCamera: false,
          deviceOrientation: DeviceOrientation.portraitUp,
        ),
        0,
      );
    });
  });

  test('toPreviewCoordinates 依角度旋轉並可鏡像', () {
    expect(toPreviewCoordinates(0.2, 0.3, rotationDegrees: 0, mirror: false), (
      0.2,
      0.3,
    ));
    final (x90, y90) = toPreviewCoordinates(
      0.2,
      0.3,
      rotationDegrees: 90,
      mirror: false,
    );
    expect(x90, closeTo(0.7, 1e-9));
    expect(y90, closeTo(0.2, 1e-9));
    final (x180, y180) = toPreviewCoordinates(
      0.2,
      0.3,
      rotationDegrees: 180,
      mirror: true,
    );
    expect(x180, closeTo(0.2, 1e-9));
    expect(y180, closeTo(0.7, 1e-9));
  });
}
