import '../../app/theme/posego_palette.dart';
import '../../l10n/app_localizations.dart';

/// 姿勢難度。
enum PoseDifficulty { beginner, mid }

/// 開發期假資料：一張姿勢卡。
///
/// **示範照全部為 AI 合成**（Gemini，2026-12-25），來源與提示詞見
/// `mobile/assets/poses/README.md`；畫面上必須標示為合成示意。後端姿勢 API
/// 接上後由正式資料取代，這個檔案只供首頁與拍攝畫面驗收外觀。
class DemoPose {
  const DemoPose({
    required this.id,
    required this.imageAsset,
    required this.tone,
    required this.difficulty,
    required this.people,
  });

  final String id;

  /// 示範照（合成）。1x 為 240×360 縮圖，3.0x 變體為 832×1248。
  final String imageAsset;

  /// 貼紙填色。紅色保留給主要動作，不用在姿勢卡上。
  final StickerTone tone;

  final PoseDifficulty difficulty;

  /// 建議人數。
  final int people;

  String title(AppLocalizations l10n) => switch (id) {
    DemoPoses.beachLookBackId => l10n.demoPoseBeachLookBack,
    DemoPoses.wallArmsUpId => l10n.demoPoseWallArmsUp,
    DemoPoses.streetWalkTurnId => l10n.demoPoseStreetWalkTurn,
    DemoPoses.cafeHairTuckId => l10n.demoPoseCafeHairTuck,
    _ => id,
  };

  /// 規格字，例如「BEGINNER · 1P」。
  String spec(AppLocalizations l10n) =>
      l10n.poseSpec(difficultyCode(l10n), people);

  String difficultyCode(AppLocalizations l10n) => switch (difficulty) {
    PoseDifficulty.beginner => l10n.difficultyBeginnerCode,
    PoseDifficulty.mid => l10n.difficultyMidCode,
  };

  String difficultyLabel(AppLocalizations l10n) => switch (difficulty) {
    PoseDifficulty.beginner => l10n.difficultyBeginner,
    PoseDifficulty.mid => l10n.difficultyMid,
  };
}

/// 首頁貼紙堆與拍攝畫面使用的四張合成示範姿勢。
abstract final class DemoPoses {
  static const beachLookBackId = 'beach-look-back';
  static const wallArmsUpId = 'wall-arms-up';
  static const streetWalkTurnId = 'street-walk-turn';
  static const cafeHairTuckId = 'cafe-hair-tuck';

  static const beachLookBack = DemoPose(
    id: beachLookBackId,
    imageAsset: 'assets/poses/beach-look-back.jpg',
    tone: StickerTone.yellow,
    difficulty: PoseDifficulty.beginner,
    people: 1,
  );

  static const all = <DemoPose>[
    beachLookBack,
    DemoPose(
      id: wallArmsUpId,
      imageAsset: 'assets/poses/wall-arms-up.jpg',
      tone: StickerTone.mint,
      difficulty: PoseDifficulty.beginner,
      people: 1,
    ),
    DemoPose(
      id: streetWalkTurnId,
      imageAsset: 'assets/poses/street-walk-turn.jpg',
      tone: StickerTone.grape,
      difficulty: PoseDifficulty.mid,
      people: 1,
    ),
    DemoPose(
      id: cafeHairTuckId,
      imageAsset: 'assets/poses/cafe-hair-tuck.jpg',
      tone: StickerTone.coral,
      difficulty: PoseDifficulty.beginner,
      people: 1,
    ),
  ];

  /// 依 id 找姿勢；找不到時回傳第一張（拍攝畫面的預設姿勢）。
  static DemoPose byId(String? id) =>
      all.firstWhere((p) => p.id == id, orElse: () => beachLookBack);
}
