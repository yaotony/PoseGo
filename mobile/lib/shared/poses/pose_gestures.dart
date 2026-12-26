import 'pose.dart';
import 'pose_catalog.dart';

/// 詳情頁「可搭配手勢」的推薦（#103）。
abstract final class PoseGestures {
  /// 推薦的手勢數量。
  static const suggestionCount = 3;

  /// 多人姿勢（[Pose.people] >= 2）可搭配的手勢：從手勢場景挑 [suggestionCount] 個，
  /// 人數相同（2 人對 2 人、3 人以上對 3 人以上）的優先，其餘補滿；
  /// 同一組內用「姿勢 slug ＋ 手勢 slug」的雜湊排序，看起來隨機但每次開同一個姿勢結果固定，
  /// 不同姿勢推薦不同手勢。1 人姿勢與手勢本身不推薦（回傳空清單）。
  static List<Pose> suggestionsFor(Pose pose, {Iterable<Pose>? catalog}) {
    if (pose.people < 2 || pose.isGesture) return const [];
    final gestures = (catalog ?? PoseCatalog.all)
        .where((p) => p.isGesture)
        .toList();
    int rank(Pose g) => _hash('${pose.slug}|${g.slug}');
    int groupOf(Pose p) => p.people >= 3 ? 3 : 2;
    final sameGroup =
        gestures.where((g) => groupOf(g) == groupOf(pose)).toList()
          ..sort((a, b) => rank(a).compareTo(rank(b)));
    final others = gestures.where((g) => groupOf(g) != groupOf(pose)).toList()
      ..sort((a, b) => rank(a).compareTo(rank(b)));
    return [...sameGroup, ...others].take(suggestionCount).toList();
  }

  /// FNV-1a 32 位元雜湊（不用 String.hashCode，它不保證跨平台、跨版本一致）。
  static int _hash(String text) {
    var h = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      h = ((h ^ unit) * 0x01000193) & 0xffffffff;
    }
    return h;
  }
}
