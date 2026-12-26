import '../../l10n/app_localizations.dart';
import 'pose.dart';
import 'pose_copy_en.dart';
import 'pose_copy_zh.dart';

/// 身體部位指示：頭、肩、手、腰、腿各一句。
class PoseBodyCopy {
  const PoseBodyCopy({
    required this.head,
    required this.shoulders,
    required this.hands,
    required this.waist,
    required this.legs,
  });

  static const empty = PoseBodyCopy(
    head: '',
    shoulders: '',
    hands: '',
    waist: '',
    legs: '',
  );

  final String head;
  final String shoulders;
  final String hands;
  final String waist;
  final String legs;

  List<String> get all => [head, shoulders, hands, waist, legs];
}

/// 一個姿勢的文案：名稱與詳情頁的四段說明。
///
/// 為什麼不放 arb：320 個姿勢 × 9 段文字 × 2 語系，放 arb 會變成近 6000 個 key，
/// 還要一個依 slug 分派的巨大 switch 才能查。姿勢文案是「內容」而不是介面字串，
/// 所以每個語系集中在 Dart 檔（`pose_copy_zh.dart`、`pose_copy_en.dart`，#52 新增的依場景
/// 分在 `copy/<語系>/<場景>.dart`），
/// 由目前的 [AppLocalizations.localeName] 選語系；介面字串（標題、chip、按鈕）仍走 arb。
/// 後端姿勢 API 接上後，文案改由 API 依語系提供。
class PoseCopy {
  const PoseCopy({
    required this.name,
    required this.body,
    required this.camera,
    required this.framing,
    required this.safety,
  });

  /// 姿勢名稱。
  final String name;

  /// 身體部位指示。
  final PoseBodyCopy body;

  /// 相機擺位：腳架高度、距離、鏡頭角度。
  final String camera;

  /// 構圖提示。
  final String framing;

  /// 安全注意。
  final String safety;

  /// 依語系取得文案表。英文以外（含裝置語系不支援時的預設）一律用繁體中文。
  static Map<String, PoseCopy> tableFor(String localeName) =>
      localeName.startsWith('en') ? poseCopyEn : poseCopyZh;

  /// 取得 [slug] 在目前語系的文案；目前語系缺稿時退回繁體中文（正本），再缺就回傳 null。
  static PoseCopy? maybeOf(AppLocalizations l10n, String slug) =>
      tableFor(l10n.localeName)[slug] ?? poseCopyZh[slug];

  /// 取得 [pose] 的文案，本機與 API 兩個來源共用。
  ///
  /// API 只提供繁體中文：繁中語系優先用 API 的 [Pose.copy]（沒有就用本機文案）；
  /// 英文語系優先用本機英文文案，沒有才退回 API 的繁中文案。
  static PoseCopy forPose(AppLocalizations l10n, Pose pose) {
    final remote = pose.copy;
    if (remote == null) return of(l10n, pose.slug);
    if (l10n.localeName.startsWith('en')) {
      return poseCopyEn[pose.slug] ?? remote;
    }
    return remote;
  }

  /// 取得 [slug] 的文案；找不到時以 slug 當名稱、說明留空，不會崩潰。
  static PoseCopy of(AppLocalizations l10n, String slug) =>
      maybeOf(l10n, slug) ??
      PoseCopy(
        name: slug,
        body: PoseBodyCopy.empty,
        camera: '',
        framing: '',
        safety: '',
      );
}
