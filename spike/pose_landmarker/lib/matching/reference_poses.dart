import '../core/pose/pose_estimator.dart';
import '../pose/blazepose_topology.dart';

/// spike 用的參考姿勢。
///
/// 座標是手寫的固定值，在寬高比 1 的正規化空間（0–1，y 向下），
/// 模擬後鏡頭拍攝、人面向鏡頭：人的左側出現在畫面右側（x 較大）。
/// 只用來比較兩種比對方法的行為，不代表正式姿勢模板的格式。
class ReferencePose {
  const ReferencePose({
    required this.id,
    required this.label,
    required this.landmarks,
  });

  final String id;
  final String label;
  final List<PoseLandmark> landmarks;

  /// 寬高比固定為 1，比對時傳給 referenceAspectRatio。
  static const double aspectRatio = 1;
}

/// 由 12 個主要關節加鼻子推出全部 33 個關鍵點（臉、手、腳以固定偏移補上）。
List<PoseLandmark> buildPose(
  Map<int, (double, double)> key, {
  double confidence = 1,
}) {
  final points = <int, (double, double)>{...key};
  (double, double) at(int i) => points[i]!;
  (double, double) offset(int from, double dx, double dy) =>
      (at(from).$1 + dx, at(from).$2 + dy);

  // 臉：以鼻子為中心。
  points[BlazePose.leftEyeInner] = offset(BlazePose.nose, 0.01, -0.015);
  points[BlazePose.leftEye] = offset(BlazePose.nose, 0.018, -0.017);
  points[BlazePose.leftEyeOuter] = offset(BlazePose.nose, 0.026, -0.016);
  points[BlazePose.rightEyeInner] = offset(BlazePose.nose, -0.01, -0.015);
  points[BlazePose.rightEye] = offset(BlazePose.nose, -0.018, -0.017);
  points[BlazePose.rightEyeOuter] = offset(BlazePose.nose, -0.026, -0.016);
  points[BlazePose.leftEar] = offset(BlazePose.nose, 0.04, -0.005);
  points[BlazePose.rightEar] = offset(BlazePose.nose, -0.04, -0.005);
  points[BlazePose.mouthLeft] = offset(BlazePose.nose, 0.012, 0.02);
  points[BlazePose.mouthRight] = offset(BlazePose.nose, -0.012, 0.02);
  // 手：在手腕附近。
  for (final (wrist, pinky, index, thumb) in const [
    (
      BlazePose.leftWrist,
      BlazePose.leftPinky,
      BlazePose.leftIndex,
      BlazePose.leftThumb,
    ),
    (
      BlazePose.rightWrist,
      BlazePose.rightPinky,
      BlazePose.rightIndex,
      BlazePose.rightThumb,
    ),
  ]) {
    points[pinky] = offset(wrist, 0.005, 0.03);
    points[index] = offset(wrist, 0, 0.035);
    points[thumb] = offset(wrist, -0.005, 0.025);
  }
  // 腳：在腳踝下方。
  points[BlazePose.leftHeel] = offset(BlazePose.leftAnkle, 0, 0.02);
  points[BlazePose.rightHeel] = offset(BlazePose.rightAnkle, 0, 0.02);
  points[BlazePose.leftFootIndex] = offset(BlazePose.leftAnkle, 0.01, 0.035);
  points[BlazePose.rightFootIndex] = offset(BlazePose.rightAnkle, -0.01, 0.035);

  return [
    for (var i = 0; i < BlazePose.landmarkCount; i++)
      PoseLandmark(
        index: i,
        x: points[i]!.$1,
        y: points[i]!.$2,
        confidence: confidence,
      ),
  ];
}

const Map<int, (double, double)> _torsoAndLegs = {
  BlazePose.nose: (0.5, 0.15),
  BlazePose.leftShoulder: (0.58, 0.28),
  BlazePose.rightShoulder: (0.42, 0.28),
  BlazePose.leftHip: (0.55, 0.55),
  BlazePose.rightHip: (0.45, 0.55),
  BlazePose.leftKnee: (0.555, 0.72),
  BlazePose.rightKnee: (0.445, 0.72),
  BlazePose.leftAnkle: (0.555, 0.88),
  BlazePose.rightAnkle: (0.445, 0.88),
};

/// 立正，雙手自然下垂。
final ReferencePose standingArmsDown = ReferencePose(
  id: 'standing_arms_down',
  label: '立正（雙手下垂）',
  landmarks: buildPose({
    ..._torsoAndLegs,
    BlazePose.leftElbow: (0.60, 0.42),
    BlazePose.rightElbow: (0.40, 0.42),
    BlazePose.leftWrist: (0.61, 0.55),
    BlazePose.rightWrist: (0.39, 0.55),
  }),
);

/// 雙手叉腰。
final ReferencePose handsOnHips = ReferencePose(
  id: 'hands_on_hips',
  label: '雙手叉腰',
  landmarks: buildPose({
    ..._torsoAndLegs,
    BlazePose.leftElbow: (0.68, 0.40),
    BlazePose.rightElbow: (0.32, 0.40),
    BlazePose.leftWrist: (0.57, 0.52),
    BlazePose.rightWrist: (0.43, 0.52),
  }),
);

/// 右手高舉過頭，左手下垂。
final ReferencePose rightArmRaised = ReferencePose(
  id: 'right_arm_raised',
  label: '右手高舉',
  landmarks: buildPose({
    ..._torsoAndLegs,
    BlazePose.leftElbow: (0.60, 0.42),
    BlazePose.leftWrist: (0.61, 0.55),
    BlazePose.rightElbow: (0.40, 0.16),
    BlazePose.rightWrist: (0.39, 0.04),
  }),
);

/// 雙手側平舉（T 字）。
final ReferencePose tPose = ReferencePose(
  id: 't_pose',
  label: 'T 字（雙手側平舉）',
  landmarks: buildPose({
    ..._torsoAndLegs,
    BlazePose.leftElbow: (0.72, 0.28),
    BlazePose.rightElbow: (0.28, 0.28),
    BlazePose.leftWrist: (0.86, 0.28),
    BlazePose.rightWrist: (0.14, 0.28),
  }),
);

final List<ReferencePose> referencePoses = [
  standingArmsDown,
  handsOnHips,
  rightArmRaised,
  tPose,
];
