import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/pose/pose_estimator.dart';
import '../pose/blazepose_topology.dart';

/// 一次比對的結果。
@immutable
class MatchResult {
  const MatchResult({
    required this.score,
    required this.usedCount,
    required this.details,
  });

  /// 0–100 的相似度；可用的關節／關鍵點不足時為 null（畫面顯示「—」）。
  final double? score;

  /// 實際納入計算的關節（角度比對）或關鍵點（距離比對）數量。
  final int usedCount;

  /// 各關節的角度差（度）或各關鍵點的正規化距離，key 為名稱。
  final Map<String, double> details;

  bool get hasScore => score != null;
}

/// 角度比對使用的關節：(名稱, 端點 a, 頂點 b, 端點 c)，計算 ∠abc。
const List<(String, int, int, int)> jointAngleDefinitions = [
  (
    'left_elbow',
    BlazePose.leftShoulder,
    BlazePose.leftElbow,
    BlazePose.leftWrist,
  ),
  (
    'right_elbow',
    BlazePose.rightShoulder,
    BlazePose.rightElbow,
    BlazePose.rightWrist,
  ),
  (
    'left_shoulder',
    BlazePose.leftElbow,
    BlazePose.leftShoulder,
    BlazePose.leftHip,
  ),
  (
    'right_shoulder',
    BlazePose.rightElbow,
    BlazePose.rightShoulder,
    BlazePose.rightHip,
  ),
  ('left_hip', BlazePose.leftShoulder, BlazePose.leftHip, BlazePose.leftKnee),
  (
    'right_hip',
    BlazePose.rightShoulder,
    BlazePose.rightHip,
    BlazePose.rightKnee,
  ),
  ('left_knee', BlazePose.leftHip, BlazePose.leftKnee, BlazePose.leftAnkle),
  ('right_knee', BlazePose.rightHip, BlazePose.rightKnee, BlazePose.rightAnkle),
];

/// 方法 A：正規化關節角度比對。
///
/// 對每個關節計算 2D 夾角（0–180 度），與參考姿勢相差 [toleranceDegrees]
/// 以上記 0 分、完全相同記 1 分，線性內插後取平均再乘 100。
///
/// 特性：不受平移、縮放、畫面內旋轉與身材比例影響；但不知道肢體的相對位置
/// （例如手在頭頂或身側，只要手肘角度相同就同分），且對前縮（肢體朝向鏡頭）敏感。
///
/// 正規化座標在非正方形畫面中會壓扁角度，所以 x 先乘上各自畫面的寬高比
/// （[candidateAspectRatio]、[referenceAspectRatio]，寬除以高）。
/// 三個點都達到 [confidenceThreshold] 的關節才納入；少於 [minJoints] 個時
/// [MatchResult.score] 為 null。
MatchResult jointAngleScore(
  List<PoseLandmark> candidate,
  List<PoseLandmark> reference, {
  double candidateAspectRatio = 1,
  double referenceAspectRatio = 1,
  double confidenceThreshold = 0.5,
  double toleranceDegrees = 60,
  int minJoints = 4,
}) {
  final cand = _confidentPoints(
    candidate,
    confidenceThreshold,
    candidateAspectRatio,
  );
  final ref = _confidentPoints(
    reference,
    confidenceThreshold,
    referenceAspectRatio,
  );
  final details = <String, double>{};
  var total = 0.0;
  for (final (name, a, b, c) in jointAngleDefinitions) {
    final candAngle = _angle(cand[a], cand[b], cand[c]);
    final refAngle = _angle(ref[a], ref[b], ref[c]);
    if (candAngle == null || refAngle == null) continue;
    final diff = (candAngle - refAngle).abs();
    details[name] = diff;
    total += (1 - diff / toleranceDegrees).clamp(0.0, 1.0);
  }
  final used = details.length;
  return MatchResult(
    score: used >= minJoints ? total / used * 100 : null,
    usedCount: used,
    details: details,
  );
}

/// 方法 B：landmark 距離比對。
///
/// 兩個姿勢各自以髖部中點為原點、以軀幹長（肩中點到髖中點）為單位正規化，
/// 再對 12 個主要關節計算平均歐氏距離；平均距離達 [toleranceTorso]（軀幹長的倍數）
/// 記 0 分、0 記 100 分，線性內插。
///
/// 特性：能分辨肢體的相對位置；但不處理畫面內旋轉（手機歪斜會扣分），
/// 身材比例（腿長、手長）不同也會扣分。
///
/// 任一方缺少可信的雙肩或雙髖時無法正規化，[MatchResult.score] 為 null；
/// 兩方都達到 [confidenceThreshold] 的關鍵點少於 [minLandmarks] 個時也是 null。
MatchResult landmarkDistanceScore(
  List<PoseLandmark> candidate,
  List<PoseLandmark> reference, {
  double candidateAspectRatio = 1,
  double referenceAspectRatio = 1,
  double confidenceThreshold = 0.5,
  double toleranceTorso = 0.5,
  int minLandmarks = 6,
}) {
  final cand = _normalizedBody(
    _confidentPoints(candidate, confidenceThreshold, candidateAspectRatio),
  );
  final ref = _normalizedBody(
    _confidentPoints(reference, confidenceThreshold, referenceAspectRatio),
  );
  if (cand == null || ref == null) {
    return const MatchResult(score: null, usedCount: 0, details: {});
  }
  final details = <String, double>{};
  var sum = 0.0;
  for (final index in BlazePose.keyBodyLandmarks) {
    final p = cand[index];
    final q = ref[index];
    if (p == null || q == null) continue;
    final d = (p - q).distance;
    details['$index'] = d;
    sum += d;
  }
  final used = details.length;
  if (used < minLandmarks) {
    return MatchResult(score: null, usedCount: used, details: details);
  }
  final mean = sum / used;
  return MatchResult(
    score: (1 - mean / toleranceTorso).clamp(0.0, 1.0) * 100,
    usedCount: used,
    details: details,
  );
}

/// 不依賴 dart:ui 的 2D 向量，讓比對邏輯可以在純 Dart 測試中執行。
@immutable
class _Vec {
  const _Vec(this.x, this.y);
  final double x;
  final double y;
  _Vec operator -(_Vec o) => _Vec(x - o.x, y - o.y);
  _Vec operator +(_Vec o) => _Vec(x + o.x, y + o.y);
  _Vec scale(double k) => _Vec(x * k, y * k);
  double get distance => math.sqrt(x * x + y * y);
}

Map<int, _Vec> _confidentPoints(
  List<PoseLandmark> landmarks,
  double threshold,
  double aspectRatio,
) => {
  for (final l in landmarks)
    if (l.confidence >= threshold) l.index: _Vec(l.x * aspectRatio, l.y),
};

double? _angle(_Vec? a, _Vec? b, _Vec? c) {
  if (a == null || b == null || c == null) return null;
  final ba = a - b;
  final bc = c - b;
  if (ba.distance == 0 || bc.distance == 0) return null;
  final dot = ba.x * bc.x + ba.y * bc.y;
  final cross = ba.x * bc.y - ba.y * bc.x;
  return math.atan2(cross.abs(), dot) * 180 / math.pi;
}

Map<int, _Vec>? _normalizedBody(Map<int, _Vec> points) {
  final ls = points[BlazePose.leftShoulder];
  final rs = points[BlazePose.rightShoulder];
  final lh = points[BlazePose.leftHip];
  final rh = points[BlazePose.rightHip];
  if (ls == null || rs == null || lh == null || rh == null) return null;
  final midHip = (lh + rh).scale(0.5);
  final midShoulder = (ls + rs).scale(0.5);
  final torso = (midShoulder - midHip).distance;
  if (torso == 0) return null;
  return {
    for (final index in BlazePose.keyBodyLandmarks)
      if (points[index] case final p?) index: (p - midHip).scale(1 / torso),
  };
}
