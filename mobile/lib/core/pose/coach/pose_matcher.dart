import 'dart:math' as math;

import '../blazepose_topology.dart';
import 'coach_cue.dart';
import 'pose_reference.dart';

/// 一個關鍵點的 2D 位置。x 已乘上畫面寬高比（寬／高），讓 x、y 同一單位，
/// 角度才不會被非正方形的畫面壓扁。
typedef BodyPoint = math.Point<double>;

/// 依 BlazePose 編號索引、已濾掉低信心的關鍵點。
typedef BodyPoints = Map<int, BodyPoint>;

/// 參考姿勢裡的一項檢查：一個關節角度或一個相對位置。
class CoachCheck {
  CoachCheck.angle(AngleTarget target)
    : joint = target.joint,
      span = null,
      target = target.target,
      tolerance = target.tolerance;

  CoachCheck.span(SpanTarget target)
    : joint = null,
      span = target.span,
      target = target.target,
      tolerance = target.tolerance;

  CoachCheck._mirror(CoachCheck other)
    : joint = other.joint?.mirrored,
      span = other.span,
      target = other.target,
      tolerance = other.tolerance;

  /// 關節角度檢查時的關節；相對位置檢查時為 null。
  final CoachJoint? joint;

  /// 相對位置檢查時的量測；關節角度檢查時為 null。
  final BodySpan? span;

  final double target;
  final double tolerance;

  /// 套到左右相反的身體上（左肩的目標改量右肩）。相對位置左右對稱，不變。
  CoachCheck get mirrored => CoachCheck._mirror(this);

  /// 量測值；需要的關鍵點不在 [points] 裡時為 null。
  double? measure(BodyPoints points) {
    final joint = this.joint;
    if (joint != null) {
      final (a, b, c) = joint.landmarks;
      return jointAngle(points[a], points[b], points[c]);
    }
    final span = this.span!;
    final torso = torsoLength(points);
    final pa = points[span.a];
    final pb = points[span.b];
    if (torso == null || pa == null || pb == null) return null;
    return pa.distanceTo(pb) / torso;
  }

  /// 偏差方向對應的提示。
  CoachCue cue({required bool tooSmall}) {
    final joint = this.joint;
    return joint != null
        ? CoachCue.forJoint(joint, tooSmall: tooSmall)
        : CoachCue.forSpan(span!, tooSmall: tooSmall);
  }
}

/// 一項檢查的量測結果。
class CheckReading {
  const CheckReading({required this.check, required this.value});

  final CoachCheck check;
  final double value;

  /// 量測值減目標值。
  double get deviation => value - check.target;

  /// 以容差為單位的偏差（無單位，角度與距離可以互相比較）。
  double get normalizedDeviation => deviation.abs() / check.tolerance;

  /// 超出「容差 × [scale]」的部分，以容差為單位；在範圍內為 0。
  double excess([double scale = 1]) => math.max(0, normalizedDeviation - scale);

  /// 現在要給的提示（依偏差方向）。
  CoachCue get cue => check.cue(tooSmall: deviation < 0);
}

/// 一次比對（一個畫面 × 一種左右對應）的結果。
class MatchEvaluation {
  const MatchEvaluation({
    required this.readings,
    required this.checkCount,
    required this.mirrored,
  });

  /// 量得到的檢查（需要的關鍵點都在畫面裡）。
  final List<CheckReading> readings;

  /// 參考姿勢的檢查總數。
  final int checkCount;

  /// 是否以左右相反的方式比對。
  final bool mirrored;

  int get missingCount => checkCount - readings.length;

  /// 量得到的檢查比例 0–1。
  double get visibleFraction =>
      checkCount == 0 ? 0 : readings.length / checkCount;

  /// 平均的平方偏差（以容差為單位），越小越像。沒有任何量測時為無限大。
  double get cost {
    if (readings.isEmpty) return double.infinity;
    var sum = 0.0;
    for (final r in readings) {
      sum += r.normalizedDeviation * r.normalizedDeviation;
    }
    return sum / readings.length;
  }
}

/// 把即時關鍵點與一個參考姿勢比對。純計算、沒有狀態，可在任何 isolate 執行。
///
/// 以正規化關節角度為主（docs/AI_SPIKE_REPORT.md §4.2）：角度不受站的遠近、
/// 在畫面中的位置與身高影響；再以「軀幹長」為單位的相對位置（雙腳、雙手距離）
/// 補足角度看不到的部分。左右鏡像由 [evaluate] 的 `mirrored` 處理。
class PoseMatcher {
  PoseMatcher(this.reference)
    : _checks = [
        for (final a in reference.angles) CoachCheck.angle(a),
        for (final s in reference.spans) CoachCheck.span(s),
      ] {
    _mirroredChecks = [for (final c in _checks) c.mirrored];
  }

  final PoseReference reference;
  final List<CoachCheck> _checks;
  late final List<CoachCheck> _mirroredChecks;

  int get checkCount => _checks.length;

  MatchEvaluation evaluate(BodyPoints points, {bool mirrored = false}) {
    final checks = mirrored ? _mirroredChecks : _checks;
    final readings = <CheckReading>[];
    for (final check in checks) {
      final value = check.measure(points);
      if (value != null) readings.add(CheckReading(check: check, value: value));
    }
    return MatchEvaluation(
      readings: readings,
      checkCount: checks.length,
      mirrored: mirrored,
    );
  }
}

/// ∠abc（b 為頂點）的 2D 夾角 0–180 度；任一點缺少或重合時為 null。
double? jointAngle(BodyPoint? a, BodyPoint? b, BodyPoint? c) {
  if (a == null || b == null || c == null) return null;
  final bax = a.x - b.x;
  final bay = a.y - b.y;
  final bcx = c.x - b.x;
  final bcy = c.y - b.y;
  if ((bax == 0 && bay == 0) || (bcx == 0 && bcy == 0)) return null;
  final dot = bax * bcx + bay * bcy;
  final cross = bax * bcy - bay * bcx;
  return math.atan2(cross.abs(), dot) * 180 / math.pi;
}

/// 肩中點到髖中點的距離；缺任何一個肩或髖時為 null。
double? torsoLength(BodyPoints points) {
  final ls = points[BlazePose.leftShoulder];
  final rs = points[BlazePose.rightShoulder];
  final lh = points[BlazePose.leftHip];
  final rh = points[BlazePose.rightHip];
  if (ls == null || rs == null || lh == null || rh == null) return null;
  final length = math.sqrt(
    math.pow((ls.x + rs.x - lh.x - rh.x) / 2, 2) +
        math.pow((ls.y + rs.y - lh.y - rh.y) / 2, 2),
  );
  return length > 1e-6 ? length : null;
}
