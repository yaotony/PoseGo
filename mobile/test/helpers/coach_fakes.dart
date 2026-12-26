import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:posego/core/pose/blazepose_topology.dart';
import 'package:posego/core/pose/coach/pose_matcher.dart';
import 'package:posego/core/pose/coach/pose_reference.dart';
import 'package:posego/core/pose/pose_estimator.dart';

/// 依關節角度組出一個面向鏡頭的 2D 人形（固定的關鍵點輸入）。
///
/// 角度定義與 [JointKind] 相同，量回來會剛好等於輸入值。以「軀幹長 = 1」為單位
/// 組好後乘上 [scale]、平移到 [origin]（肩中點）；[legScale] 改變腿長（模擬身高、
/// 比例不同），[swapSides] 把左右編號對調（模擬左右相反的做法）。
/// 被拍的人面向鏡頭時，他的左側在畫面右側（+x）。
BodyPoints poseFromAngles({
  double leftShoulder = 10,
  double rightShoulder = 10,
  double leftElbow = 175,
  double rightElbow = 175,
  double leftHip = 178,
  double rightHip = 178,
  double leftKnee = 178,
  double rightKnee = 178,
  double scale = 0.3,
  math.Point<double> origin = const math.Point(0.5, 0.3),
  double legScale = 1,
  bool swapSides = false,
}) {
  // 肩與髖同寬：軀幹垂直，直立時雙腿與軀幹在同一條線上、不會交叉。
  const shoulderHalf = 0.2;
  const hipHalf = 0.2;
  const upperArm = 0.6;
  const forearm = 0.55;
  final thigh = 0.9 * legScale;
  final shin = 0.85 * legScale;

  final points = <int, math.Point<double>>{};
  for (final side in BodySide.values) {
    final left = side == BodySide.left;
    final out = left ? 1.0 : -1.0;
    final shoulder = math.Point(out * shoulderHalf, 0.0);
    final hip = math.Point(out * hipHalf, 1.0);

    final down = _unit(hip - shoulder);
    final upperDir = _rotate(
      down,
      -out * _rad(left ? leftShoulder : rightShoulder),
    );
    final elbow = shoulder + upperDir * upperArm;
    // 手肘往身體內側彎。
    final foreDir = _rotate(
      upperDir,
      out * _rad(180 - (left ? leftElbow : rightElbow)),
    );
    final wrist = elbow + foreDir * forearm;

    final up = _unit(shoulder - hip);
    final thighDir = _rotate(up, out * _rad(left ? leftHip : rightHip));
    final knee = hip + thighDir * thigh;
    final shinDir = _rotate(
      thighDir,
      out * _rad(180 - (left ? leftKnee : rightKnee)),
    );
    // 膝蓋往內彎，小腿回到髖的正下方附近。
    final ankle = knee + shinDir * shin;

    final ids = left
        ? (
            BlazePose.leftShoulder,
            BlazePose.leftElbow,
            BlazePose.leftWrist,
            BlazePose.leftHip,
            BlazePose.leftKnee,
            BlazePose.leftAnkle,
          )
        : (
            BlazePose.rightShoulder,
            BlazePose.rightElbow,
            BlazePose.rightWrist,
            BlazePose.rightHip,
            BlazePose.rightKnee,
            BlazePose.rightAnkle,
          );
    points[ids.$1] = shoulder;
    points[ids.$2] = elbow;
    points[ids.$3] = wrist;
    points[ids.$4] = hip;
    points[ids.$5] = knee;
    points[ids.$6] = ankle;
  }
  final result = <int, BodyPoint>{
    for (final MapEntry(:key, :value) in points.entries)
      (swapSides ? _swap(key) : key): BodyPoint(
        origin.x + value.x * scale,
        origin.y + value.y * scale,
      ),
  };
  return result;
}

/// 把 [BodyPoints] 包成 estimator 輸出的 [PoseFrame]（x 除回畫面寬高比）。
PoseFrame frameOf(
  BodyPoints points, {
  required DateTime timestamp,
  double aspectRatio = 1,
  double confidence = 0.9,
}) => PoseFrame(
  timestamp: timestamp,
  landmarks: [
    for (final MapEntry(:key, :value) in points.entries)
      PoseLandmark(
        index: key,
        x: value.x / aspectRatio,
        y: value.y,
        confidence: confidence,
      ),
  ],
);

/// 去掉指定的關鍵點（模擬不在畫面裡或信心太低）。
BodyPoints without(BodyPoints points, Iterable<int> indexes) {
  final drop = indexes.toSet();
  return {
    for (final e in points.entries)
      if (!drop.contains(e.key)) e.key: e.value,
  };
}

/// 讀 repo 裡的參考姿勢檔（測試在 mobile/ 執行）。
PoseReference loadReferenceAsset(String slug) {
  final file = File('assets/poses/references/$slug.json');
  return PoseReference.fromJson(
    (jsonDecode(file.readAsStringSync()) as Map).cast<String, Object?>(),
  );
}

/// 讀 repo 裡的參考姿勢檔，但視為已審核（測試用）。
///
/// repo 內的參考檔目前都是 `reviewed: false`（待實機覆核）；這裡沿用檔內的角度數值，
/// 只在測試中套上審核欄位，用來驗證「已審核姿勢會出提示」的行為。
PoseReference loadReviewedReferenceAsset(String slug) {
  final json =
      (jsonDecode(
          File('assets/poses/references/$slug.json').readAsStringSync(),
        ) as Map).cast<String, Object?>()
        ..['reviewed'] = true
        ..['reviewedBy'] = 'test'
        ..['reviewedAt'] = '2026-12-25';
  return PoseReference.fromJson(json);
}

/// 只有關節角度目標的參考姿勢（測試遲滯用）。
PoseReference referenceOf(
  Map<CoachJoint, double> targets, {
  double tolerance = 20,
  bool reviewed = true,
  bool mirrorable = true,
  List<SpanTarget> spans = const [],
}) => PoseReference(
  slug: 'test-pose',
  reviewed: reviewed,
  reviewedBy: reviewed ? 'test' : null,
  reviewedAt: reviewed ? '2026-12-25' : null,
  mirrorable: mirrorable,
  angles: [
    for (final MapEntry(:key, :value) in targets.entries)
      AngleTarget(joint: key, target: value, tolerance: tolerance),
  ],
  spans: spans,
);

int _swap(int index) {
  const pairs = {
    BlazePose.leftShoulder: BlazePose.rightShoulder,
    BlazePose.leftElbow: BlazePose.rightElbow,
    BlazePose.leftWrist: BlazePose.rightWrist,
    BlazePose.leftHip: BlazePose.rightHip,
    BlazePose.leftKnee: BlazePose.rightKnee,
    BlazePose.leftAnkle: BlazePose.rightAnkle,
  };
  for (final MapEntry(:key, :value) in pairs.entries) {
    if (index == key) return value;
    if (index == value) return key;
  }
  return index;
}

double _rad(double degrees) => degrees * math.pi / 180;

math.Point<double> _unit(math.Point<double> p) => p * (1 / p.magnitude);

/// 以 x 往右、y 往下的座標旋轉 [angle] 弧度。
math.Point<double> _rotate(math.Point<double> p, double angle) => math.Point(
  p.x * math.cos(angle) - p.y * math.sin(angle),
  p.x * math.sin(angle) + p.y * math.cos(angle),
);
