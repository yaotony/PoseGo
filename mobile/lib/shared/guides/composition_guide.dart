import '../../l10n/app_localizations.dart';
import 'composition_guide_en.dart';
import 'composition_guide_zh.dart';

/// 指南裡的一條技巧：小標與一段說明。
class GuideTip {
  const GuideTip({required this.title, required this.body});

  final String title;
  final String body;
}

/// 指南的一個段落：標題、開場一句、數條技巧。
class GuideSection {
  const GuideSection({
    required this.id,
    required this.title,
    required this.intro,
    required this.tips,
  });

  /// 段落識別字，測試與 key 用（不隨語系變）。
  final String id;
  final String title;
  final String intro;
  final List<GuideTip> tips;
}

/// 構圖指南：景別、裁切位置、構圖法、顏色搭配與常見錯誤。
///
/// 為什麼不放 arb：這是「內容」不是介面字串，比照姿勢文案（`PoseCopy`）
/// 每個語系集中在一個 Dart 檔，由目前語系選用；畫面標題與按鈕仍走 arb。
///
/// 內容依下列公開教學以自己的話整理，不逐字轉載（#66）：
/// - Look Pretty 美日誌〈人像攝影如何構圖才好看？搞懂特寫、遠近景〉（景別與裁切位置）
/// - 山姆攝影〈人像構圖技巧：三分法、引導線、框架、留白 8 種構圖〉（構圖法、顏色搭配、常見錯誤）
class CompositionGuide {
  const CompositionGuide({
    required this.title,
    required this.intro,
    required this.sections,
  });

  final String title;
  final String intro;
  final List<GuideSection> sections;

  /// 依語系取得指南。英文以外（含裝置語系不支援時的預設）一律用繁體中文。
  static CompositionGuide of(AppLocalizations l10n) =>
      l10n.localeName.startsWith('en')
      ? compositionGuideEn
      : compositionGuideZh;
}
