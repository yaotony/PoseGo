import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';

/// 貼紙的陰影深度。
enum StickerElevation {
  /// 小貼紙：logo、名牌、提示。
  low,

  /// 大貼紙：姿勢卡、倒數。
  lifted,
}

/// 「行李箱貼紙」材質：白色模切邊、圓角、向下位移的柔邊陰影、可旋轉。
///
/// 姿勢卡、倒數、修正提示、logo、名牌都用這個 widget，不另外畫外框。
/// - [fill] 未指定時用白色；[foreground] 未指定時用墨色。內容的預設文字色與圖示色會套用 [foreground]；
///   但主題的 TextTheme 樣式自帶墨色，子內容用 `textTheme.xxx` 時要自己 `copyWith(color: foreground)`。
/// - [angle] 以「度」為單位，正值順時針；方向合約建議 ±3–6°，超過 ±8° 會 assert。
/// - [shape] 為 [BoxShape.circle] 時是圓形貼紙（倒數），此時 [borderRadius] 不使用。
/// - 有 [onTap] 時整張貼紙是一個按鈕（含觸控回饋與 button semantics）。
class StickerCard extends StatelessWidget {
  const StickerCard({
    super.key,
    required this.child,
    this.fill,
    this.foreground,
    this.angle = 0,
    this.showEdge = true,
    this.edgeWidth = PoseGoSticker.edge,
    this.borderRadius = PoseGoRadius.sticker,
    this.shape = BoxShape.rectangle,
    this.padding = const EdgeInsets.all(PoseGoSpace.sm),
    this.elevation = StickerElevation.lifted,
    this.onTap,
    this.semanticLabel,
  }) : assert(
         angle >= -PoseGoSticker.maxAngle && angle <= PoseGoSticker.maxAngle,
         '貼紙旋轉角請保持在 ±8° 內，避免兒童感',
       );

  /// 從 [StickerTone] 建立：填色與前景色一起決定，確保對比。
  factory StickerCard.tone({
    Key? key,
    required StickerTone tone,
    required PoseGoPalette palette,
    required Widget child,
    double angle = 0,
    bool showEdge = true,
    double edgeWidth = PoseGoSticker.edge,
    double borderRadius = PoseGoRadius.sticker,
    BoxShape shape = BoxShape.rectangle,
    EdgeInsetsGeometry padding = const EdgeInsets.all(PoseGoSpace.sm),
    StickerElevation elevation = StickerElevation.lifted,
    VoidCallback? onTap,
    String? semanticLabel,
  }) => StickerCard(
    key: key,
    fill: tone.fill(palette),
    foreground: tone.foreground(palette),
    angle: angle,
    showEdge: showEdge,
    edgeWidth: edgeWidth,
    borderRadius: borderRadius,
    shape: shape,
    padding: padding,
    elevation: elevation,
    onTap: onTap,
    semanticLabel: semanticLabel,
    child: child,
  );

  final Widget child;
  final Color? fill;
  final Color? foreground;
  final double angle;
  final bool showEdge;
  final double edgeWidth;
  final double borderRadius;
  final BoxShape shape;
  final EdgeInsetsGeometry padding;
  final StickerElevation elevation;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fillColor = fill ?? p.stickerEdge;
    final fg = foreground ?? p.ink;
    final edge = showEdge ? edgeWidth : 0.0;
    final isCircle = shape == BoxShape.circle;
    final outerRadius = isCircle ? null : BorderRadius.circular(borderRadius);
    final innerRadius = isCircle
        ? null
        : BorderRadius.circular(math.max(0, borderRadius - edge));
    final shadows = switch (elevation) {
      StickerElevation.low => PoseGoShadow.low(p.ink),
      StickerElevation.lifted => PoseGoShadow.lifted(p.ink),
    };
    final innerShape = isCircle
        ? const CircleBorder()
        : RoundedRectangleBorder(borderRadius: innerRadius!);

    Widget content = DefaultTextStyle.merge(
      style: TextStyle(color: fg),
      child: IconTheme.merge(
        data: IconThemeData(color: fg),
        child: Padding(padding: padding, child: child),
      ),
    );

    content = Material(
      color: fillColor,
      shape: innerShape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, customBorder: innerShape, child: content),
    );

    Widget sticker = DecoratedBox(
      decoration: BoxDecoration(
        color: p.stickerEdge,
        shape: shape,
        borderRadius: outerRadius,
        boxShadow: shadows,
      ),
      child: Padding(padding: EdgeInsets.all(edge), child: content),
    );

    if (onTap != null || semanticLabel != null) {
      sticker = Semantics(
        button: onTap != null,
        label: semanticLabel,
        onTap: onTap,
        excludeSemantics: semanticLabel != null,
        child: sticker,
      );
    }

    if (angle == 0) return sticker;
    return Transform.rotate(angle: angle * math.pi / 180, child: sticker);
  }
}
