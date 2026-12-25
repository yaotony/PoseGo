import '../../app/theme/posego_palette.dart';
import 'pose.dart';

/// 32 個開發期姿勢（8 場景 × 女 2、男 2）。
///
/// 內容與 repo 根目錄的 `assets/poses/catalog.json` 一致（唯一依據），由
/// `test/pose_catalog_test.dart` 比對 slug、場景、性別、難度、構圖與示範照路徑。
/// 選擇 Dart 常數而不是啟動時讀 JSON：資料是同步可用的，畫面與測試不用處理載入中狀態；
/// 後端姿勢 API 接上後改由 API 提供。
///
/// 每個場景的四張貼紙填色各不相同（黃／薄荷／葡萄紫／珊瑚，不用紅）。
abstract final class PoseCatalog {
  /// 拍攝畫面未指定姿勢時的預設姿勢，也是相機預覽 placeholder 的示範照。
  static const defaultPoseId = 'beach-look-back';

  static const all = <Pose>[
    Pose(
      slug: 'beach-look-back',
      scene: PoseScene.beach,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.yellow,
    ),
    Pose(
      slug: 'beach-sit-knees',
      scene: PoseScene.beach,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.mint,
    ),
    Pose(
      slug: 'beach-walk-away',
      scene: PoseScene.beach,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    ),
    Pose(
      slug: 'beach-squat-look',
      scene: PoseScene.beach,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.mid,
      framing: PoseFraming.full,
      tone: StickerTone.coral,
    ),
    Pose(
      slug: 'mountain-arms-wide',
      scene: PoseScene.mountain,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.mint,
    ),
    Pose(
      slug: 'mountain-sit-rock',
      scene: PoseScene.mountain,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    ),
    Pose(
      slug: 'mountain-point-far',
      scene: PoseScene.mountain,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.coral,
    ),
    Pose(
      slug: 'mountain-trail-walk',
      scene: PoseScene.mountain,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.mid,
      framing: PoseFraming.full,
      tone: StickerTone.yellow,
    ),
    Pose(
      slug: 'street-walk-turn',
      scene: PoseScene.city,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.mid,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    ),
    Pose(
      slug: 'city-lean-pole',
      scene: PoseScene.city,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.coral,
    ),
    Pose(
      slug: 'wall-arms-up',
      scene: PoseScene.city,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.mint,
    ),
    Pose(
      slug: 'city-crosswalk-stride',
      scene: PoseScene.city,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.mid,
      framing: PoseFraming.full,
      tone: StickerTone.yellow,
    ),
    Pose(
      slug: 'garden-smell-flower',
      scene: PoseScene.garden,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.half,
      tone: StickerTone.coral,
    ),
    Pose(
      slug: 'garden-twirl',
      scene: PoseScene.garden,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.mid,
      framing: PoseFraming.full,
      tone: StickerTone.yellow,
    ),
    Pose(
      slug: 'garden-bench-relax',
      scene: PoseScene.garden,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.mint,
    ),
    Pose(
      slug: 'garden-path-hands-pocket',
      scene: PoseScene.garden,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    ),
    Pose(
      slug: 'cafe-hair-tuck',
      scene: PoseScene.cafe,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.half,
      tone: StickerTone.coral,
    ),
    Pose(
      slug: 'cafe-cup-window',
      scene: PoseScene.cafe,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.half,
      tone: StickerTone.yellow,
    ),
    Pose(
      slug: 'cafe-chin-rest',
      scene: PoseScene.cafe,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.half,
      tone: StickerTone.mint,
    ),
    Pose(
      slug: 'cafe-door-lean',
      scene: PoseScene.cafe,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    ),
    Pose(
      slug: 'landmark-back-look',
      scene: PoseScene.landmark,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.yellow,
    ),
    Pose(
      slug: 'landmark-jump',
      scene: PoseScene.landmark,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.mid,
      framing: PoseFraming.full,
      tone: StickerTone.mint,
    ),
    Pose(
      slug: 'landmark-arms-cross',
      scene: PoseScene.landmark,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    ),
    Pose(
      slug: 'landmark-step-up',
      scene: PoseScene.landmark,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.mid,
      framing: PoseFraming.full,
      tone: StickerTone.coral,
    ),
    Pose(
      slug: 'indoor-window-light',
      scene: PoseScene.indoor,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.half,
      tone: StickerTone.mint,
    ),
    Pose(
      slug: 'indoor-sofa-curl',
      scene: PoseScene.indoor,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    ),
    Pose(
      slug: 'indoor-stair-sit',
      scene: PoseScene.indoor,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.coral,
    ),
    Pose(
      slug: 'indoor-doorframe',
      scene: PoseScene.indoor,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.yellow,
    ),
    Pose(
      slug: 'other-umbrella',
      scene: PoseScene.other,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    ),
    Pose(
      slug: 'other-bike-lean',
      scene: PoseScene.other,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.coral,
    ),
    Pose(
      slug: 'other-skateboard',
      scene: PoseScene.other,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.mint,
    ),
    Pose(
      slug: 'other-sunset-silhouette',
      scene: PoseScene.other,
      gender: PoseGender.male,
      difficulty: PoseDifficulty.mid,
      framing: PoseFraming.full,
      tone: StickerTone.yellow,
    ),
  ];

  static final Map<String, Pose> _bySlug = {for (final p in all) p.slug: p};

  /// 依 slug 找姿勢；找不到時回傳 null。
  static Pose? byId(String? id) => id == null ? null : _bySlug[id];

  /// 預設姿勢。
  static Pose get defaultPose => _bySlug[defaultPoseId]!;

  /// 依 slug 找姿勢；找不到時回傳預設姿勢（拍攝畫面用）。
  static Pose byIdOrDefault(String? id) => byId(id) ?? defaultPose;
}
