import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:posego_pose_spike/core/pose/pose_estimator.dart';
import 'package:posego_pose_spike/matching/pose_matching.dart';
import 'package:posego_pose_spike/matching/reference_poses.dart';
import 'package:posego_pose_spike/pose/blazepose_topology.dart';

/// 對每個關鍵點套用同一個座標轉換。
List<PoseLandmark> transform(
  List<PoseLandmark> pose,
  (double, double) Function(double x, double y) f, {
  Map<int, double> confidence = const {},
}) => [
  for (final l in pose)
    () {
      final (x, y) = f(l.x, l.y);
      return PoseLandmark(
        index: l.index,
        x: x,
        y: y,
        confidence: confidence[l.index] ?? l.confidence,
      );
    }(),
];

/// 以 (cx, cy) 為中心旋轉 [degrees]（畫面內旋轉，模擬手機歪斜）。
(double, double) Function(double, double) rotateAround(
  double degrees, {
  double cx = 0.5,
  double cy = 0.5,
}) {
  final r = degrees * math.pi / 180;
  return (x, y) {
    final dx = x - cx;
    final dy = y - cy;
    return (
      cx + dx * math.cos(r) - dy * math.sin(r),
      cy + dx * math.sin(r) + dy * math.cos(r),
    );
  };
}

void main() {
  final reference = standingArmsDown.landmarks;

  group('兩種比對共同行為', () {
    test('完全相同的姿勢都是 100 分', () {
      expect(jointAngleScore(reference, reference).score, closeTo(100, 1e-9));
      expect(
        landmarkDistanceScore(reference, reference).score,
        closeTo(100, 1e-9),
      );
    });

    test('平移加等比縮放（人站遠一點、偏一邊）兩種都是 100 分', () {
      final moved = transform(
        reference,
        (x, y) => (x * 0.6 + 0.1, y * 0.6 + 0.2),
      );
      expect(jointAngleScore(moved, reference).score, closeTo(100, 1e-6));
      expect(landmarkDistanceScore(moved, reference).score, closeTo(100, 1e-6));
    });

    test('不同姿勢兩種都低於相同姿勢', () {
      for (final other in [handsOnHips, rightArmRaised, tPose]) {
        final angle = jointAngleScore(other.landmarks, reference).score!;
        final distance = landmarkDistanceScore(
          other.landmarks,
          reference,
        ).score!;
        expect(angle, lessThan(95), reason: '${other.id} 角度');
        expect(distance, lessThan(95), reason: '${other.id} 距離');
      }
    });

    test('寬高比校正：同一姿勢放進 9:16 畫面的正規化座標仍是 100 分', () {
      // 參考在正方形空間；把它放進寬 9、高 16 的畫面（x 方向被拉長成 16/9 倍）。
      const aspect = 9 / 16;
      final inPortrait = transform(
        reference,
        (x, y) => (0.5 + (x - 0.5) / aspect * 0.5, 0.25 + y * 0.5),
      );
      expect(
        jointAngleScore(
          inPortrait,
          reference,
          candidateAspectRatio: aspect,
        ).score,
        closeTo(100, 1e-6),
      );
      expect(
        landmarkDistanceScore(
          inPortrait,
          reference,
          candidateAspectRatio: aspect,
        ).score,
        closeTo(100, 1e-6),
      );
      // 不校正時角度會被扭曲。
      expect(jointAngleScore(inPortrait, reference).score, lessThan(100));
    });
  });

  group('jointAngleScore（正規化關節角度比對）', () {
    test('T 字對立正：只有兩肩差約 90 度，其餘關節相同，約 75 分', () {
      final result = jointAngleScore(tPose.landmarks, reference);
      expect(result.usedCount, 8);
      expect(result.details['left_shoulder'], greaterThan(60));
      expect(result.details['right_shoulder'], greaterThan(60));
      expect(result.details['left_knee'], closeTo(0, 1e-9));
      expect(result.score, closeTo(75, 2));
    });

    test('畫面內旋轉 20 度（手機歪斜）不影響角度比對', () {
      final tilted = transform(reference, rotateAround(20));
      expect(jointAngleScore(tilted, reference).score, closeTo(100, 1e-6));
    });

    test('身材比例不同（腿長 1.3 倍）對角度比對影響很小', () {
      // 腿不是完全垂直，單向拉長會讓膝、髖角度有些微變化，但仍接近滿分。
      final longLegs = transform(
        reference,
        (x, y) => (x, y > 0.55 ? 0.55 + (y - 0.55) * 1.3 : y),
      );
      expect(jointAngleScore(longLegs, reference).score, greaterThan(99));
    });

    test('低信心關鍵點不納入：右手腕信心 0.1 且位置錯亂時仍為 100 分', () {
      final noisy = [
        for (final l in reference)
          l.index == BlazePose.rightWrist
              ? PoseLandmark(index: l.index, x: 0.9, y: 0.05, confidence: 0.1)
              : l,
      ];
      final result = jointAngleScore(noisy, reference);
      expect(result.usedCount, 7);
      expect(result.details.containsKey('right_elbow'), isFalse);
      expect(result.score, closeTo(100, 1e-9));
    });

    test('可用關節少於 minJoints 時沒有分數', () {
      final mostlyHidden = transform(
        reference,
        (x, y) => (x, y),
        confidence: {
          for (final i in BlazePose.keyBodyLandmarks)
            if (i != BlazePose.leftShoulder &&
                i != BlazePose.leftElbow &&
                i != BlazePose.leftWrist &&
                i != BlazePose.leftHip)
              i: 0.0,
        },
      );
      final result = jointAngleScore(mostlyHidden, reference);
      expect(result.usedCount, 2); // 左手肘、左肩
      expect(result.score, isNull);
    });
  });

  group('landmarkDistanceScore（landmark 距離比對）', () {
    test('畫面內旋轉 20 度會扣分（與角度比對的差異）', () {
      final tilted = transform(reference, rotateAround(20));
      final score = landmarkDistanceScore(tilted, reference).score!;
      expect(score, lessThan(90));
    });

    test('身材比例不同（腿長 1.3 倍）扣分明顯多於角度比對', () {
      final longLegs = transform(
        reference,
        (x, y) => (x, y > 0.55 ? 0.55 + (y - 0.55) * 1.3 : y),
      );
      final distance = landmarkDistanceScore(longLegs, reference).score!;
      final angle = jointAngleScore(longLegs, reference).score!;
      expect(distance, lessThan(95));
      expect(distance, lessThan(angle));
    });

    test('能分辨手的位置：叉腰比 T 字更接近立正', () {
      final hips = landmarkDistanceScore(
        handsOnHips.landmarks,
        reference,
      ).score!;
      final t = landmarkDistanceScore(tPose.landmarks, reference).score!;
      expect(hips, greaterThan(t));
    });

    test('缺少可信的肩或髖時無法正規化，沒有分數', () {
      final noHip = transform(
        reference,
        (x, y) => (x, y),
        confidence: {BlazePose.leftHip: 0.2},
      );
      final result = landmarkDistanceScore(noHip, reference);
      expect(result.score, isNull);
      expect(result.usedCount, 0);
    });

    test('分數下限為 0', () {
      final far = transform(tPose.landmarks, (x, y) => (x, y)).map((l) {
        // 把四肢拉到很遠的地方，但保留肩、髖讓正規化成立。
        const keep = {
          BlazePose.leftShoulder,
          BlazePose.rightShoulder,
          BlazePose.leftHip,
          BlazePose.rightHip,
        };
        return keep.contains(l.index)
            ? l
            : PoseLandmark(
                index: l.index,
                x: l.x * 5,
                y: l.y * 5,
                confidence: 1,
              );
      }).toList();
      expect(landmarkDistanceScore(far, reference).score, 0);
    });
  });

  test('參考姿勢都有完整 33 個關鍵點', () {
    for (final pose in referencePoses) {
      expect(
        pose.landmarks,
        hasLength(BlazePose.landmarkCount),
        reason: pose.id,
      );
      expect(
        pose.landmarks.map((l) => l.index).toSet(),
        hasLength(BlazePose.landmarkCount),
      );
    }
  });
}
