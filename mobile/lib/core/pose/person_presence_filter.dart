import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'pose_detection_thresholds.dart';
import 'pose_estimator.dart';

/// 單一畫面「是不是人」的判定結果。
enum PersonPresenceCheck {
  /// 看起來是人。
  passed,

  /// 模型沒有回傳任何關鍵點。
  noPose,

  /// 有核心關鍵點（雙肩、雙髖）缺少或信心值不足。
  weakCore,

  /// 骨架外框太小（畫面角落的碎片）。
  tooSmall,
}

/// [PersonPresenceFilter] 的門檻。預設值取自 `pose_detection_thresholds.dart`。
@immutable
class PersonPresenceTuning {
  const PersonPresenceTuning({
    this.minCoreConfidence = kPersonCoreMinConfidence,
    this.boxLandmarkMinConfidence = kPersonBoxLandmarkMinConfidence,
    this.minBoxExtent = kPersonMinBoxExtent,
    this.requiredConsecutiveFrames = kPersonRequiredConsecutiveFrames,
  }) : assert(minCoreConfidence >= 0 && minCoreConfidence <= 1),
       assert(boxLandmarkMinConfidence >= 0 && boxLandmarkMinConfidence <= 1),
       assert(minBoxExtent >= 0 && minBoxExtent <= 1),
       assert(requiredConsecutiveFrames >= 1);

  /// 不過濾：只要模型回傳關鍵點就當成有人（測試座標轉換等不相干的行為用）。
  static const off = PersonPresenceTuning(
    minCoreConfidence: 0,
    minBoxExtent: 0,
    requiredConsecutiveFrames: 1,
  );

  /// 見 [kPersonCoreMinConfidence]。
  final double minCoreConfidence;

  /// 見 [kPersonBoxLandmarkMinConfidence]。
  final double boxLandmarkMinConfidence;

  /// 見 [kPersonMinBoxExtent]。
  final double minBoxExtent;

  /// 見 [kPersonRequiredConsecutiveFrames]。
  final int requiredConsecutiveFrames;

  @override
  bool operator ==(Object other) =>
      other is PersonPresenceTuning &&
      other.minCoreConfidence == minCoreConfidence &&
      other.boxLandmarkMinConfidence == boxLandmarkMinConfidence &&
      other.minBoxExtent == minBoxExtent &&
      other.requiredConsecutiveFrames == requiredConsecutiveFrames;

  @override
  int get hashCode => Object.hash(
    minCoreConfidence,
    boxLandmarkMinConfidence,
    minBoxExtent,
    requiredConsecutiveFrames,
  );
}

/// 判斷單一畫面的關鍵點看起來是不是一個人（不考慮連續畫面）。
///
/// [landmarks] 是預覽座標（0–1），依 [PoseLandmark.index] 對應 BlazePose 編號，
/// 不要求依序或完整。
PersonPresenceCheck checkPersonPresence(
  List<PoseLandmark> landmarks, {
  PersonPresenceTuning tuning = const PersonPresenceTuning(),
}) {
  if (landmarks.isEmpty) return PersonPresenceCheck.noPose;

  final byIndex = {for (final l in landmarks) l.index: l};
  for (final index in kPersonCoreLandmarks) {
    final confidence = byIndex[index]?.confidence ?? 0;
    if (confidence < tuning.minCoreConfidence) {
      return PersonPresenceCheck.weakCore;
    }
  }

  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = double.negativeInfinity;
  var maxY = double.negativeInfinity;
  for (final l in landmarks) {
    if (l.confidence < tuning.boxLandmarkMinConfidence) continue;
    minX = math.min(minX, l.x);
    maxX = math.max(maxX, l.x);
    minY = math.min(minY, l.y);
    maxY = math.max(maxY, l.y);
  }
  final extent = minX.isFinite ? math.max(maxX - minX, maxY - minY) : 0.0;
  if (extent < tuning.minBoxExtent) return PersonPresenceCheck.tooSmall;

  return PersonPresenceCheck.passed;
}

/// 「這是不是一個人」的過濾器（#114）：單一畫面要通過 [checkPersonPresence]，
/// 而且連續 [PersonPresenceTuning.requiredConsecutiveFrames] 個畫面都通過才放行。
///
/// 任何一個畫面不通過就立刻擋下並重新累積，避免誤判的骨架觸發修正提示或自動倒數。
/// 每個辨識串流用一個實例；串流停止後呼叫 [reset]。
class PersonPresenceFilter {
  PersonPresenceFilter([this.tuning = const PersonPresenceTuning()]);

  final PersonPresenceTuning tuning;

  int _streak = 0;
  PersonPresenceCheck? _lastCheck;

  /// 目前連續通過的畫面數。
  int get streak => _streak;

  /// 最近一個畫面的判定結果；還沒有畫面或剛 [reset] 時為 null。
  PersonPresenceCheck? get lastCheck => _lastCheck;

  /// 判定一個畫面；回傳 true 表示這個畫面可以當成「偵測到人」。
  bool accept(List<PoseLandmark> landmarks) {
    final check = checkPersonPresence(landmarks, tuning: tuning);
    _lastCheck = check;
    if (check != PersonPresenceCheck.passed) {
      _streak = 0;
      return false;
    }
    // 只需要知道是否達到門檻，不必無限累加。
    _streak = math.min(_streak + 1, tuning.requiredConsecutiveFrames);
    return _streak >= tuning.requiredConsecutiveFrames;
  }

  /// 清除連續通過的計數（例如辨識停止後重新開始）。
  void reset() {
    _streak = 0;
    _lastCheck = null;
  }
}
