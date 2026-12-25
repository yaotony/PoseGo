import 'package:flutter/material.dart';

import 'posego_palette.dart';

/// 字型家族（內建字型，見 pubspec.yaml 與 assets/fonts/README.md）。
abstract final class PoseGoFonts {
  /// 中文顯示與內文：Noto Sans TC 500／700／900。
  static const sans = 'NotoSansTC';

  /// 英文規格字與數字：Archivo 窄體 700／800／900。沒有中文字，缺字退回 [sans]。
  static const spec = 'Archivo';
}

/// Material [TextTheme]：全部用 Noto Sans TC、墨色。
///
/// 標題一律 900（方向合約：深墨色重字重），內文 500，標籤 700。
TextTheme buildPoseGoTextTheme(PoseGoPalette p) {
  TextStyle s(double size, FontWeight weight, {double height = 1.3}) =>
      TextStyle(
        fontFamily: PoseGoFonts.sans,
        fontSize: size,
        fontWeight: weight,
        height: height,
        color: p.ink,
      );
  const black = FontWeight.w900;
  const bold = FontWeight.w700;
  const medium = FontWeight.w500;
  return TextTheme(
    displayLarge: s(57, black, height: 1.1),
    displayMedium: s(45, black, height: 1.1),
    displaySmall: s(36, black, height: 1.1),
    // 首頁大標：30px、行高 1.1、字距 -2%。
    headlineLarge: s(30, black, height: 1.15).copyWith(letterSpacing: -0.6),
    headlineMedium: s(26, black, height: 1.2),
    headlineSmall: s(22, black, height: 1.25),
    titleLarge: s(20, black),
    // 修正提示：18px 900，紅底白字仍屬大字，對比 3.4:1 過 AA 大字門檻。
    titleMedium: s(18, black),
    // 姿勢名、名牌。
    titleSmall: s(15, black),
    bodyLarge: s(16, medium, height: 1.5),
    bodyMedium: s(14, medium, height: 1.5),
    bodySmall: s(12, medium, height: 1.4),
    labelLarge: s(15, bold),
    labelMedium: s(13, bold),
    labelSmall: s(11, bold),
  );
}

/// Archivo 規格字樣式（ThemeExtension）。用 `context.type` 取得。
@immutable
class PoseGoType extends ThemeExtension<PoseGoType> {
  const PoseGoType({
    required this.spec,
    required this.countdown,
    required this.segment,
  });

  factory PoseGoType.from(PoseGoPalette p) => PoseGoType(
    // 姿勢卡規格：BEGINNER · 1P。大寫、字距 8%。
    spec: TextStyle(
      fontFamily: PoseGoFonts.spec,
      fontFamilyFallback: const [PoseGoFonts.sans],
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.9,
      height: 1.2,
      color: p.ink,
    ),
    // 倒數數字：遠處（2–4 公尺）也看得到。
    countdown: TextStyle(
      fontFamily: PoseGoFonts.spec,
      fontSize: 72,
      fontWeight: FontWeight.w900,
      height: 1,
      color: p.ink,
    ),
    // 計時器分段「3 秒」：數字用 Archivo，中文退回 Noto Sans TC。
    segment: TextStyle(
      fontFamily: PoseGoFonts.spec,
      fontFamilyFallback: const [PoseGoFonts.sans],
      fontSize: 14,
      fontWeight: FontWeight.w800,
      height: 1.2,
      color: p.ink,
    ),
  );

  final TextStyle spec;
  final TextStyle countdown;
  final TextStyle segment;

  @override
  PoseGoType copyWith({
    TextStyle? spec,
    TextStyle? countdown,
    TextStyle? segment,
  }) => PoseGoType(
    spec: spec ?? this.spec,
    countdown: countdown ?? this.countdown,
    segment: segment ?? this.segment,
  );

  @override
  PoseGoType lerp(PoseGoType? other, double t) {
    if (other == null) return this;
    return PoseGoType(
      spec: TextStyle.lerp(spec, other.spec, t)!,
      countdown: TextStyle.lerp(countdown, other.countdown, t)!,
      segment: TextStyle.lerp(segment, other.segment, t)!,
    );
  }
}

/// `context.type` 取得 Archivo 規格字樣式。
extension PoseGoTypeContext on BuildContext {
  PoseGoType get type =>
      Theme.of(this).extension<PoseGoType>() ??
      PoseGoType.from(PoseGoPalette.sticker);
}
