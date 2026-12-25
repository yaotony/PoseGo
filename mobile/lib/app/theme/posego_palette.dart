import 'package:flutter/material.dart';

/// 姿拍 PoseGo 的品牌色票（ThemeExtension）。
///
/// 欄位依 `.impeccable/surfaces/mobile-app.md` 的「行李箱貼紙」方向合約命名，
/// 目前只填中性灰階的 [PoseGoPalette.neutral]；#2 會新增貼紙色票的實際值，
/// 並在 [AppTheme] 換掉預設值，畫面程式碼不用改。
@immutable
class PoseGoPalette extends ThemeExtension<PoseGoPalette> {
  const PoseGoPalette({
    required this.ground,
    required this.ink,
    required this.stickerEdge,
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

  /// App shell 階段的中性色。
  static const neutral = PoseGoPalette(
    ground: Color(0xFFF4F4F5),
    ink: Color(0xFF1F1F23),
    stickerEdge: Color(0xFFFFFFFF),
    stickerRed: Color(0xFF8E8E93),
    stickerYellow: Color(0xFFB0B0B5),
    stickerMint: Color(0xFF9C9CA1),
    stickerGrape: Color(0xFF7C7C82),
    stickerCoral: Color(0xFFA3A3A8),
    primaryAction: Color(0xFF3A3A40),
    onPrimaryAction: Color(0xFFFFFFFF),
    currentStep: Color(0xFF5A5A60),
    achieved: Color(0xFF4A4A50),
    needsAdjustment: Color(0xFF6A6A70),
  );

  /// 畫面地面色（方向合約：天空藍）。
  final Color ground;

  /// 主要文字色（方向合約：深墨紫黑）。
  final Color ink;

  /// 貼紙模切白邊。
  final Color stickerEdge;

  /// 五個貼紙填色。
  final Color stickerRed;
  final Color stickerYellow;
  final Color stickerMint;
  final Color stickerGrape;
  final Color stickerCoral;

  /// 主要動作（快門、拍攝入口）。方向合約：紅色只保留給這裡。
  final Color primaryAction;
  final Color onPrimaryAction;

  /// 「現在這一步」的強調色（方向合約：黃色）。
  final Color currentStep;

  /// 修正提示：已達成（綠）。
  final Color achieved;

  /// 修正提示：要調整（紅）。
  final Color needsAdjustment;

  /// 依序列出五個貼紙色，方便輪流套用到姿勢卡。
  List<Color> get stickerColors => [
    stickerRed,
    stickerYellow,
    stickerMint,
    stickerGrape,
    stickerCoral,
  ];

  @override
  PoseGoPalette copyWith({
    Color? ground,
    Color? ink,
    Color? stickerEdge,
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
      stickerEdge: stickerEdge ?? this.stickerEdge,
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
      stickerEdge: mix(stickerEdge, other.stickerEdge),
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

/// `context.palette` 取得目前主題的品牌色票。
extension PoseGoPaletteContext on BuildContext {
  PoseGoPalette get palette =>
      Theme.of(this).extension<PoseGoPalette>() ?? PoseGoPalette.neutral;
}
