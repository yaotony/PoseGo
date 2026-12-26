import '../../app/theme/posego_palette.dart';
import '../../l10n/app_localizations.dart';

/// 拍攝場景。順序即圖鑑分組與篩選 chip 的順序，[slug] 對應 catalog.json 的 `scene`。
enum PoseScene {
  beach('beach'),
  mountain('mountain'),
  city('city'),
  garden('garden'),
  cafe('cafe'),
  landmark('landmark'),
  indoor('indoor'),
  other('other');

  const PoseScene(this.slug);

  final String slug;

  String label(AppLocalizations l10n) => switch (this) {
    PoseScene.beach => l10n.sceneBeach,
    PoseScene.mountain => l10n.sceneMountain,
    PoseScene.city => l10n.sceneCity,
    PoseScene.garden => l10n.sceneGarden,
    PoseScene.cafe => l10n.sceneCafe,
    PoseScene.landmark => l10n.sceneLandmark,
    PoseScene.indoor => l10n.sceneIndoor,
    PoseScene.other => l10n.sceneOther,
  };
}

/// 示範者性別。多人姿勢為 [any]。[code] 對應 catalog.json 的 `gender`（F／M）。
enum PoseGender {
  female('F'),
  male('M'),
  any('any');

  const PoseGender(this.code);

  final String code;

  /// 另一個性別；[any] 沒有另一個性別。
  PoseGender? get opposite => switch (this) {
    PoseGender.female => PoseGender.male,
    PoseGender.male => PoseGender.female,
    PoseGender.any => null,
  };

  String label(AppLocalizations l10n) => switch (this) {
    PoseGender.female => l10n.genderFemale,
    PoseGender.male => l10n.genderMale,
    PoseGender.any => l10n.genderAny,
  };
}

/// 姿勢難度。[slug] 對應 catalog.json 的 `difficulty`。
enum PoseDifficulty {
  beginner('beginner'),
  mid('mid');

  const PoseDifficulty(this.slug);

  final String slug;

  /// 規格字用的大寫英文代碼（Archivo）。
  String code(AppLocalizations l10n) => switch (this) {
    PoseDifficulty.beginner => l10n.difficultyBeginnerCode,
    PoseDifficulty.mid => l10n.difficultyMidCode,
  };

  String label(AppLocalizations l10n) => switch (this) {
    PoseDifficulty.beginner => l10n.difficultyBeginner,
    PoseDifficulty.mid => l10n.difficultyMid,
  };
}

/// 構圖：全身或半身。[slug] 對應 catalog.json 的 `framing`。
enum PoseFraming {
  full('full'),
  half('half');

  const PoseFraming(this.slug);

  final String slug;

  String label(AppLocalizations l10n) => switch (this) {
    PoseFraming.full => l10n.framingFull,
    PoseFraming.half => l10n.framingHalf,
  };
}

/// 拍照風格。[slug] 對應 catalog.json 的 `style`。
enum PoseStyle {
  natural('natural'),
  romantic('romantic'),
  friends('friends'),
  family('family'),
  playful('playful'),
  editorial('editorial');

  const PoseStyle(this.slug);

  final String slug;

  String label(AppLocalizations l10n) => switch (this) {
    PoseStyle.natural => l10n.styleNatural,
    PoseStyle.romantic => l10n.styleRomantic,
    PoseStyle.friends => l10n.styleFriends,
    PoseStyle.family => l10n.styleFamily,
    PoseStyle.playful => l10n.stylePlayful,
    PoseStyle.editorial => l10n.styleEditorial,
  };
}

/// 相機角度：平視、低角度（由下往上拍）、高角度（由上往下拍）。
/// [slug] 對應 catalog.json 的 `camera_angle`。
enum CameraAngle {
  eyeLevel('eye_level'),
  lowAngle('low'),
  highAngle('high');

  const CameraAngle(this.slug);

  final String slug;

  String label(AppLocalizations l10n) => switch (this) {
    CameraAngle.eyeLevel => l10n.angleEyeLevel,
    CameraAngle.lowAngle => l10n.angleLow,
    CameraAngle.highAngle => l10n.angleHigh,
  };
}

/// 一個姿勢的結構化資料（不含文案）。
///
/// 清單在 [PoseCatalog]，必須與 repo 根目錄的 `assets/poses/catalog.json` 一致
/// （`test/pose_catalog_test.dart` 會比對）。姿勢名稱與四段說明依語系放在
/// `pose_copy_*.dart`，用 [PoseCopy.of] 取得。
///
/// **示範照全部為 AI 合成**（Gemini），畫面上必須標示為合成示意；
/// 上架前要換成真人授權照。
class Pose {
  const Pose({
    required this.slug,
    required this.scene,
    required this.gender,
    required this.difficulty,
    required this.framing,
    required this.style,
    required this.cameraAngle,
    required this.tone,
    this.people = 1,
  });

  /// 唯一識別，也是路由 id 與示範照檔名。
  final String slug;
  final PoseScene scene;
  final PoseGender gender;
  final PoseDifficulty difficulty;
  final PoseFraming framing;
  final PoseStyle style;
  final CameraAngle cameraAngle;

  /// 貼紙填色。紅色保留給主要動作，不用在姿勢卡上。
  final StickerTone tone;

  /// 建議人數。
  final int people;

  /// 示範照（合成）。1x 為最長邊 360 的縮圖，`3.0x/` 變體最長邊 1080（JPEG 品質 75，
  /// 由 `tool/poses/sync_pose_assets.py` 壓縮）。
  /// 檔案可能還沒到，顯示時一定要有 errorBuilder（見 `PosePhoto`）。
  String get imageAsset => 'assets/poses/$slug.jpg';

  /// 規格字，例如「BEGINNER · 女生」。
  String spec(AppLocalizations l10n) =>
      l10n.poseSpec(difficulty.code(l10n), gender.label(l10n));
}
