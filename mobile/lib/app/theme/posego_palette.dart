import 'package:flutter/material.dart';

/// 姿拍 PoseGo 的品牌色票（ThemeExtension）。
///
/// 色值依 `.impeccable/surfaces/mobile-app.md` 的「行李箱貼紙」方向合約；
/// 畫面不寫死顏色，一律從這裡或由這裡導出的 [ColorScheme] 取色。
///
/// 狀態色規則（DESIGN.md「狀態色」）：
/// - 紅 [primaryAction]／[needsAdjustment]：只給主要動作（快門、拍攝入口）與「要調整」的提示。
/// - 黃 [currentStep]：只給「現在這一步」（倒數、作用中的開關）。
/// - 薄荷 [achieved]：已達成。
/// - 葡萄紫、珊瑚：姿勢貼紙的填色與篩選 chip 的選取態，不承載狀態。
@immutable
class PoseGoPalette extends ThemeExtension<PoseGoPalette> {
  const PoseGoPalette({
    required this.ground,
    required this.ink,
    required this.inkMuted,
    required this.stickerEdge,
    required this.mutedSurface,
    required this.stickerRed,
    required this.stickerYellow,
    required this.stickerMint,
    required this.stickerGrape,
    required this.stickerCoral,
    required this.primaryAction,
    required this.onPrimaryAction,
    required this.currentStep,
    required this.achieved,
    required this.needsAdjustment,
  });

  /// 「行李箱貼紙」方向的正式色票。
  static const sticker = PoseGoPalette(
    ground: Color(0xFF9EDCFF),
    ink: Color(0xFF1F1A2E),
    inkMuted: Color(0xFF6B6480),
    stickerEdge: Color(0xFFFFFFFF),
    mutedSurface: Color(0xFFEEF0F7),
    stickerRed: Color(0xFFFF4747),
    stickerYellow: Color(0xFFFFD93D),
    stickerMint: Color(0xFF33D6A6),
    stickerGrape: Color(0xFF8A5CFF),
    stickerCoral: Color(0xFFFF7A59),
    primaryAction: Color(0xFFFF4747),
    onPrimaryAction: Color(0xFFFFFFFF),
    currentStep: Color(0xFFFFD93D),
    achieved: Color(0xFF33D6A6),
    needsAdjustment: Color(0xFFFF4747),
  );

  /// 畫面地面色（天空藍）。
  final Color ground;

  /// 主要文字色（深墨紫黑）。
  final Color ink;

  /// 次要文字與未選取的圖示（白底對比 5.6:1）。
  final Color inkMuted;

  /// 貼紙模切白邊，也是浮動分頁列、控制列等白色材質。
  final Color stickerEdge;

  /// 白色材質上的次要底色（計時器軌道、次要圓鈕）。
  final Color mutedSurface;

  /// 五個貼紙填色。
  final Color stickerRed;
  final Color stickerYellow;
  final Color stickerMint;
  final Color stickerGrape;
  final Color stickerCoral;

  /// 主要動作（快門、拍攝入口）。紅色只保留給這裡與 [needsAdjustment]。
  final Color primaryAction;
  final Color onPrimaryAction;

  /// 「現在這一步」（倒數、作用中）。黃色不做其他用途。
  final Color currentStep;

  /// 修正提示：已達成。
  final Color achieved;

  /// 修正提示：要調整。
  final Color needsAdjustment;

  @override
  PoseGoPalette copyWith({
    Color? ground,
    Color? ink,
    Color? inkMuted,
    Color? stickerEdge,
    Color? mutedSurface,
    Color? stickerRed,
    Color? stickerYellow,
    Color? stickerMint,
    Color? stickerGrape,
    Color? stickerCoral,
    Color? primaryAction,
    Color? onPrimaryAction,
    Color? currentStep,
    Color? achieved,
    Color? needsAdjustment,
  }) {
    return PoseGoPalette(
      ground: ground ?? this.ground,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      stickerEdge: stickerEdge ?? this.stickerEdge,
      mutedSurface: mutedSurface ?? this.mutedSurface,
      stickerRed: stickerRed ?? this.stickerRed,
      stickerYellow: stickerYellow ?? this.stickerYellow,
      stickerMint: stickerMint ?? this.stickerMint,
      stickerGrape: stickerGrape ?? this.stickerGrape,
      stickerCoral: stickerCoral ?? this.stickerCoral,
      primaryAction: primaryAction ?? this.primaryAction,
      onPrimaryAction: onPrimaryAction ?? this.onPrimaryAction,
      currentStep: currentStep ?? this.currentStep,
      achieved: achieved ?? this.achieved,
      needsAdjustment: needsAdjustment ?? this.needsAdjustment,
    );
  }

  @override
  PoseGoPalette lerp(PoseGoPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return PoseGoPalette(
      ground: mix(ground, other.ground),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      stickerEdge: mix(stickerEdge, other.stickerEdge),
      mutedSurface: mix(mutedSurface, other.mutedSurface),
      stickerRed: mix(stickerRed, other.stickerRed),
      stickerYellow: mix(stickerYellow, other.stickerYellow),
      stickerMint: mix(stickerMint, other.stickerMint),
      stickerGrape: mix(stickerGrape, other.stickerGrape),
      stickerCoral: mix(stickerCoral, other.stickerCoral),
      primaryAction: mix(primaryAction, other.primaryAction),
      onPrimaryAction: mix(onPrimaryAction, other.onPrimaryAction),
      currentStep: mix(currentStep, other.currentStep),
      achieved: mix(achieved, other.achieved),
      needsAdjustment: mix(needsAdjustment, other.needsAdjustment),
    );
  }
}

/// 貼紙的填色角色。每個角色有固定的前景色，確保對比：
/// 紅、葡萄紫配白字；黃、薄荷、珊瑚、白配墨色字（珊瑚配白字只有 2.6:1，改用墨色）。
enum StickerTone {
  white,
  red,
  yellow,
  mint,
  grape,
  coral;

  Color fill(PoseGoPalette p) => switch (this) {
    StickerTone.white => p.stickerEdge,
    StickerTone.red => p.stickerRed,
    StickerTone.yellow => p.stickerYellow,
    StickerTone.mint => p.stickerMint,
    StickerTone.grape => p.stickerGrape,
    StickerTone.coral => p.stickerCoral,
  };

  Color foreground(PoseGoPalette p) => switch (this) {
    StickerTone.red || StickerTone.grape => p.stickerEdge,
    _ => p.ink,
  };
}

/// `context.palette` 取得目前主題的品牌色票。
extension PoseGoPaletteContext on BuildContext {
  PoseGoPalette get palette =>
      Theme.of(this).extension<PoseGoPalette>() ?? PoseGoPalette.sticker;
}
