import '../pose_estimator.dart';
import 'pose_matcher.dart';

/// 把 [PoseFrame] 轉成比對用的 [BodyPoints]：濾掉信心低於 [threshold] 的關鍵點，
/// x 乘上畫面寬高比 [aspectRatio]（寬／高；未知時視為 1）。
BodyPoints bodyPointsFromFrame(
  PoseFrame frame, {
  required double threshold,
  double? aspectRatio,
}) {
  final ratio = (aspectRatio == null || aspectRatio <= 0) ? 1.0 : aspectRatio;
  return {
    for (final l in frame.landmarks)
      if (l.confidence >= threshold) l.index: BodyPoint(l.x * ratio, l.y),
  };
}
