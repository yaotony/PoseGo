import 'package:flutter/material.dart';

import 'posego_palette.dart';

/// 集中定義 App 主題。所有畫面只從 [Theme] 與 [PoseGoPalette] 取色取字，
/// 不在畫面裡寫死顏色，#2 套用「行李箱貼紙」方向時只需要改這裡。
abstract final class AppTheme {
  /// 淺色主題（戶外強光優先；深色模式是否提供尚未決定）。
  static ThemeData light({PoseGoPalette palette = PoseGoPalette.neutral}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.primaryAction,
      brightness: Brightness.light,
      surface: palette.ground,
      onSurface: palette.ink,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.ground,
      extensions: <ThemeExtension<dynamic>>[palette],
      // 大控制項：戶外單手操作，按鈕至少 56dp 高。
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      ),
    );
  }
}
