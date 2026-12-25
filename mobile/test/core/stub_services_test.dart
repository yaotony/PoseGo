import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/pose/pose_estimator.dart';

void main() {
  group('StubCameraService', () {
    test('倒數依序發出剩餘秒數到 0', () async {
      final camera = StubCameraService(tick: Duration.zero);
      final values = await camera
          .startCountdown(const Duration(seconds: 3))
          .toList();
      expect(values, [3, 2, 1, 0]);
    });

    test('連拍回傳指定張數，且不接受 0 張', () async {
      final camera = StubCameraService();
      await camera.initialize();
      expect(camera.isInitialized, isTrue);
      expect(await camera.capture(burstCount: 3), hasLength(3));
      expect(() => camera.capture(burstCount: 0), throwsArgumentError);
      await camera.dispose();
      expect(camera.isInitialized, isFalse);
    });
  });

  group('StubPoseEstimator', () {
    test('start 後發出預設的結果，並可依可信度篩選關鍵點', () async {
      final frame = PoseFrame(
        timestamp: DateTime.utc(2026),
        landmarks: const [
          PoseLandmark(index: 0, x: 0.5, y: 0.2, confidence: 0.9),
          PoseLandmark(index: 1, x: 0.4, y: 0.4, confidence: 0.3),
        ],
      );
      final estimator = StubPoseEstimator(scriptedFrames: [frame]);
      final received = estimator.frames.first;
      await estimator.start();
      expect(estimator.isRunning, isTrue);
      final first = await received;
      expect(first.landmarksAbove(estimator.confidenceThreshold), hasLength(1));
      await estimator.stop();
      expect(estimator.isRunning, isFalse);
      await estimator.dispose();
    });

    test('可信度門檻只接受 0 到 1', () {
      final estimator = StubPoseEstimator();
      expect(() => estimator.confidenceThreshold = 1.5, throwsRangeError);
      estimator.confidenceThreshold = 0.7;
      expect(estimator.confidenceThreshold, 0.7);
    });
  });
}
