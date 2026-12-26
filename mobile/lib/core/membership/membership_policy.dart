import '../../shared/poses/pose_catalog.dart';
import '../../shared/poses/pose_filter.dart';
import '../../shared/poses/pose.dart';
import '../capture/composition_guide_settings.dart';
import 'membership_gate.dart';

/// 免費與會員的範圍（owner 2026-12-26 決定，#96）。
abstract final class MembershipPolicy {
  /// 每個場景免費的 2 人姿勢式數（依目錄順序，owner 2026-12-26 決定，#101）。
  static const freeDuoPerScene = 2;

  /// 手勢場景（#103）免費的式數（依目錄順序）。
  static const freeGesturePoses = 4;

  /// 免費姿勢：每個場景依目錄順序取 1 人女 4 式＋男 4 式，再加 2 人前 2 式
  /// （8 個場景共 64 + 16 = 80 式）；3 人以上全部會員專屬。
  /// 手勢場景不分人數，依目錄順序前 [freeGesturePoses] 式免費（共 84 式）。
  ///
  /// 算的是完整的本機目錄，不是畫面上看到的順序，使用者用篩選或搜尋都繞不過鎖。
  /// 不在本機目錄裡的 slug（例如雲端來源新增的姿勢）一律視為會員專屬。
  static final Set<String> freePoseSlugs = {
    ...PoseCatalog.all
        .where((p) => p.scene == PoseScene.gesture)
        .take(freeGesturePoses)
        .map((p) => p.slug),
    for (final scene in PoseScene.values.where(
      (s) => s != PoseScene.gesture,
    )) ...[
      for (final pose in PoseFilter.preview([
        for (final p in PoseCatalog.all)
          if (p.scene == scene && p.people == 1) p,
      ], limit: 8))
        pose.slug,
      for (final pose
          in PoseCatalog.all
              .where((p) => p.scene == scene && p.people == 2)
              .take(freeDuoPerScene))
        pose.slug,
    ],
  };

  static bool isPoseUnlocked(String slug, MembershipGate gate) =>
      gate.isUnlocked(MembershipFeature.allPoses) ||
      freePoseSlugs.contains(slug);

  /// 免費的構圖模式。
  static const freeCompositionModes = {
    CompositionMode.off,
    CompositionMode.thirds,
  };

  static bool isCompositionUnlocked(
    CompositionMode mode,
    MembershipGate gate,
  ) =>
      gate.isUnlocked(MembershipFeature.allCompositionModes) ||
      freeCompositionModes.contains(mode);

  /// 非會員選到付費模式時退回三分法（含「自動」解析出的模式、會員過期後的舊選擇）。
  static CompositionMode clampComposition(
    CompositionMode mode,
    MembershipGate gate,
  ) => isCompositionUnlocked(mode, gate) ? mode : CompositionMode.thirds;

  /// 免費的連拍張數。
  static const freeBurst = 1;

  static bool isAutoCountdownAndBurstUnlocked(MembershipGate gate) =>
      gate.isUnlocked(MembershipFeature.autoCountdownAndBurst);
}
