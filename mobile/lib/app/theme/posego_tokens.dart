import 'package:flutter/painting.dart';

/// 間距。4 的倍數；畫面左右邊界統一 [gutter]。
abstract final class PoseGoSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// 畫面左右邊界。
  static const double gutter = 16;

  /// 浮動條（分頁列、拍攝控制列）與螢幕邊緣的距離。
  static const double floatInset = 14;
}

/// 圓角。
abstract final class PoseGoRadius {
  /// 貼紙外框（方向合約：16px）。
  static const double sticker = 16;

  /// 小貼紙（提示、姿勢名牌）。
  static const double stickerSmall = 12;

  /// 篩選 chip。
  static const double chip = 8;

  /// 貼紙裡的示範照。
  static const double photo = 6;

  /// 浮動分頁列。
  static const double navBar = 24;

  /// 拍攝控制列。
  static const double controlBar = 28;
}

/// 貼紙材質。
abstract final class PoseGoSticker {
  /// 白色模切邊寬度（方向合約：5px）。
  static const double edge = 5;

  /// 小貼紙（提示、名牌）的白邊。
  static const double edgeSmall = 4;

  /// 姿勢卡的白邊。草稿 B 的姿勢卡白邊實測約 13px，比合約的 5px 厚；
  /// 取 10px，讓大張貼紙在天空藍上仍有明確的模切輪廓。
  static const double edgeLarge = 10;

  /// 倒數貼紙的白邊。
  static const double edgeCountdown = 6;

  /// 旋轉角的允許範圍（度）。超出這個範圍會開始像兒童貼紙簿。
  static const double minAngle = 2;
  static const double maxAngle = 8;
}

/// 陰影：一律向下位移、柔邊、負擴散，讓貼紙看起來微微翹起，而不是浮在空中。
abstract final class PoseGoShadow {
  /// 大貼紙（姿勢卡、倒數）。
  static List<BoxShadow> lifted(Color ink) => [
    BoxShadow(
      color: ink.withValues(alpha: 0.5),
      offset: const Offset(0, 10),
      blurRadius: 18,
      spreadRadius: -10,
    ),
  ];

  /// 小貼紙（logo、名牌、提示）。
  static List<BoxShadow> low(Color ink) => [
    BoxShadow(
      color: ink.withValues(alpha: 0.4),
      offset: const Offset(0, 6),
      blurRadius: 12,
      spreadRadius: -6,
    ),
  ];

  /// 浮動條（分頁列、控制列）。
  static List<BoxShadow> floating(Color ink) => [
    BoxShadow(
      color: ink.withValues(alpha: 0.5),
      offset: const Offset(0, 12),
      blurRadius: 24,
      spreadRadius: -12,
    ),
  ];

  /// 篩選 chip：硬邊下移，像貼在紙上的厚度。
  static List<BoxShadow> chip(Color ink) => [
    BoxShadow(color: ink.withValues(alpha: 0.15), offset: const Offset(0, 3)),
  ];
}
