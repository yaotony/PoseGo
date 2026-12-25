import 'package:flutter/material.dart';

import 'posego_palette.dart';
import 'posego_tokens.dart';
import 'posego_typography.dart';

/// 集中定義 App 主題。所有畫面只從 [Theme]、[PoseGoPalette] 與 [PoseGoType]
/// 取色取字；元件主題（分頁列、chip、分段按鈕、開關）全部從色票導出。
abstract final class AppTheme {
  /// 淺色主題（戶外強光優先；深色模式是否提供尚未決定）。
  static ThemeData light({PoseGoPalette palette = PoseGoPalette.sticker}) {
    final p = palette;
    final textTheme = buildPoseGoTextTheme(p);
    final type = PoseGoType.from(p);

    // primary 用墨色而不是紅色：紅色只保留給快門與拍攝入口，
    // 一般的 FilledButton（下一步、允許相機）不該搶走主要動作的顏色。
    final scheme = ColorScheme(
      brightness: Brightness.light,
      primary: p.ink,
      onPrimary: p.stickerEdge,
      primaryContainer: p.currentStep,
      onPrimaryContainer: p.ink,
      secondary: p.stickerGrape,
      onSecondary: p.stickerEdge,
      secondaryContainer: p.mutedSurface,
      onSecondaryContainer: p.ink,
      tertiary: p.achieved,
      onTertiary: p.ink,
      error: p.needsAdjustment,
      onError: p.onPrimaryAction,
      surface: p.ground,
      onSurface: p.ink,
      onSurfaceVariant: p.inkMuted,
      surfaceContainerLowest: p.stickerEdge,
      surfaceContainerLow: p.stickerEdge,
      surfaceContainer: p.stickerEdge,
      surfaceContainerHigh: p.mutedSurface,
      surfaceContainerHighest: p.mutedSurface,
      outline: p.inkMuted,
      outlineVariant: p.mutedSurface,
      shadow: p.ink,
      inverseSurface: p.ink,
      onInverseSurface: p.stickerEdge,
    );

    WidgetStateProperty<T> selected<T>(T on, T off) =>
        WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? on : off,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: PoseGoFonts.sans,
      textTheme: textTheme,
      scaffoldBackgroundColor: p.ground,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[p, type],
      appBarTheme: AppBarTheme(
        backgroundColor: p.ground,
        foregroundColor: p.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      // 大控制項：戶外單手操作，按鈕至少 56dp 高。
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          backgroundColor: p.ink,
          foregroundColor: p.stickerEdge,
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PoseGoRadius.sticker),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          backgroundColor: p.stickerEdge,
          foregroundColor: p.ink,
          side: BorderSide.none,
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PoseGoRadius.sticker),
          ),
        ),
      ),
      // 圓形圖示鈕：白色材質、墨色圖示，觸控區至少 48dp。
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          backgroundColor: p.stickerEdge,
          foregroundColor: p.ink,
          minimumSize: const Size.square(48),
          iconSize: 24,
        ),
      ),
      // 底部分頁列：白色材質、沒有選取膠囊，選取以墨色與粗字表示。
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        elevation: 0,
        backgroundColor: p.stickerEdge,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: selected(
          IconThemeData(color: p.ink, size: 26),
          IconThemeData(color: p.inkMuted, size: 26),
        ),
        labelTextStyle: selected(
          textTheme.labelSmall!.copyWith(color: p.ink),
          textTheme.labelSmall!.copyWith(color: p.inkMuted),
        ),
      ),
      // 篩選 chip：未選為白色貼紙，選取的填色由各類別指定（預設黃色）。
      chipTheme: ChipThemeData(
        backgroundColor: p.stickerEdge,
        selectedColor: p.currentStep,
        disabledColor: p.mutedSurface,
        checkmarkColor: p.ink,
        showCheckmark: false,
        elevation: 0,
        pressElevation: 0,
        side: BorderSide.none,
        labelStyle: textTheme.labelMedium,
        // chip 本身高 40dp；觸控區不外擴（見 HomeFilterChip），讓厚度陰影貼齊。
        padding: const EdgeInsets.symmetric(
          horizontal: PoseGoSpace.xs,
          vertical: PoseGoSpace.sm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PoseGoRadius.chip),
        ),
      ),
      // 計時器分段：淺灰軌道，選取段為墨色白字。
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: selected(p.ink, p.mutedSurface),
          foregroundColor: selected(p.stickerEdge, p.ink),
          textStyle: WidgetStatePropertyAll(type.segment),
          side: const WidgetStatePropertyAll(BorderSide.none),
          minimumSize: const WidgetStatePropertyAll(Size(64, 40)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: PoseGoSpace.md),
          ),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      // 開關：作用中是「現在這一步」，所以軌道用黃色、圓鈕用墨色。
      switchTheme: SwitchThemeData(
        trackColor: selected(p.currentStep, p.mutedSurface),
        thumbColor: selected(p.ink, p.inkMuted),
        trackOutlineColor: selected(p.ink, p.inkMuted),
        trackOutlineWidth: const WidgetStatePropertyAll(1.5),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.ink,
        contentTextStyle: textTheme.bodyMedium!.copyWith(color: p.stickerEdge),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PoseGoRadius.stickerSmall),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.ink,
        linearTrackColor: p.stickerEdge,
      ),
      listTileTheme: ListTileThemeData(iconColor: p.ink, textColor: p.ink),
    );
  }
}
