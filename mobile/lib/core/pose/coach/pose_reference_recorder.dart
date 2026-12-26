import '../blazepose_topology.dart';
import 'pose_matcher.dart';
import 'pose_reference.dart';

/// 從實機錄到的關鍵點產生參考姿勢檔，供人工審核。
///
/// 每個畫面量一次 8 個關節角度與 2 個相對位置，取中位數當目標（比平均更不怕
/// 偶發的誤判），並保留各關鍵點的中位數位置供審核者對照。產出一律
/// `reviewed: false`：審核者刪掉與這個姿勢無關的項目、調整容差、填上審核者與日期，
/// 才改成 true（流程見 docs/COACH_REFERENCE_POSES.md）。
class PoseReferenceRecorder {
  PoseReferenceRecorder({
    this.angleTolerance = 20,
    this.spanTolerance = 0.3,
    this.minFrames = 5,
  });

  /// 產出的預設容差（度）。
  final double angleTolerance;

  /// 產出的預設相對位置容差（軀幹長的倍數）。
  final double spanTolerance;

  /// 至少要錄到幾個有人的畫面才產出。
  final int minFrames;

  final List<BodyPoints> _frames = [];

  int get frameCount => _frames.length;

  void add(BodyPoints points) {
    if (points.isNotEmpty) _frames.add(points);
  }

  void clear() => _frames.clear();

  /// 產生參考姿勢；畫面不足或量不到任何關節時回傳 null。
  PoseReference? build({required String slug, required DateTime recordedAt}) {
    if (_frames.length < minFrames) return null;
    final angles = <AngleTarget>[];
    for (final joint in CoachJoint.values) {
      final check = CoachCheck.angle(
        AngleTarget(joint: joint, target: 0, tolerance: angleTolerance),
      );
      final median = _median(_frames.map(check.measure));
      if (median != null) {
        angles.add(
          AngleTarget(joint: joint, target: median, tolerance: angleTolerance),
        );
      }
    }
    if (angles.isEmpty) return null;
    final spans = <SpanTarget>[];
    for (final span in BodySpan.values) {
      final check = CoachCheck.span(
        SpanTarget(span: span, target: 0, tolerance: spanTolerance),
      );
      final median = _median(_frames.map(check.measure));
      if (median != null) {
        spans.add(
          SpanTarget(span: span, target: median, tolerance: spanTolerance),
        );
      }
    }
    final date = recordedAt.toIso8601String().substring(0, 10);
    return PoseReference(
      slug: slug,
      reviewed: false,
      source: 'device-recording',
      notes:
          '$date 實機錄製 ${_frames.length} 個畫面的中位數；'
          '待審核：刪掉與姿勢無關的項目、調整容差、填 reviewedBy／reviewedAt 後改 reviewed: true。',
      angles: angles,
      spans: spans,
      landmarks: [
        for (var index = 0; index < BlazePose.landmarkCount; index++)
          if (_medianPoint(index) case final point?)
            ReferenceLandmark(
              index: index,
              x: point.x,
              y: point.y,
              confidence: _presence(index),
            ),
      ],
    );
  }

  BodyPoint? _medianPoint(int index) {
    final xs = _median(_frames.map((f) => f[index]?.x));
    final ys = _median(_frames.map((f) => f[index]?.y));
    return xs == null || ys == null ? null : BodyPoint(xs, ys);
  }

  /// 這個關鍵點在多少比例的畫面中達到信心門檻。
  double _presence(int index) =>
      _frames.where((f) => f.containsKey(index)).length / _frames.length;
}

double? _median(Iterable<double?> values) {
  final sorted = values.whereType<double>().toList()..sort();
  if (sorted.isEmpty) return null;
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}
