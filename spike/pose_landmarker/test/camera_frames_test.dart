import 'dart:typed_data';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:posego_pose_spike/pose/camera_frames.dart';

void main() {
  group('yuv420ToRgba', () {
    test('灰階（U=V=128）轉成 R=G=B，alpha 255', () {
      // 2x2，Y 分別為 16（黑）與 235（白）。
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
        // 每列 4 bytes，後 2 bytes 是 padding。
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

    test('stride 不正確時丟出 ArgumentError', () {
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
    });
  });

  group('uprightRotationDegrees', () {
    test('Android 後鏡頭直拿：感光元件 90 度就轉 90', () {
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
    });

    test('Android 前鏡頭直拿：感光元件 270 度就轉 270', () {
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

    test('iOS 畫面已是直式（高 >= 寬）時不轉', () {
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

  group('toPreviewCoordinates', () {
    test('旋轉 90 度：送進去畫面的左上角對應直立畫面的右上角', () {
      final (x, y) = toPreviewCoordinates(
        0,
        0,
        rotationDegrees: 90,
        mirror: false,
      );
      expect((x, y), (1.0, 0.0));
    });

    test('旋轉 0／180／270 與鏡像', () {
      expect(
        toPreviewCoordinates(0.2, 0.3, rotationDegrees: 0, mirror: false),
        (0.2, 0.3),
      );
      final (x180, y180) = toPreviewCoordinates(
        0.2,
        0.3,
        rotationDegrees: 180,
        mirror: false,
      );
      expect(x180, closeTo(0.8, 1e-9));
      expect(y180, closeTo(0.7, 1e-9));
      final (x270, y270) = toPreviewCoordinates(
        0.2,
        0.3,
        rotationDegrees: 270,
        mirror: false,
      );
      expect(x270, closeTo(0.3, 1e-9));
      expect(y270, closeTo(0.8, 1e-9));
      final (xm, ym) = toPreviewCoordinates(
        0.2,
        0.3,
        rotationDegrees: 0,
        mirror: true,
      );
      expect(xm, closeTo(0.8, 1e-9));
      expect(ym, closeTo(0.3, 1e-9));
    });
  });
}
