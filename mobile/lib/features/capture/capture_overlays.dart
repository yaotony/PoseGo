import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/capture/composition_guide_settings.dart';
import 'live_pose_overlay.dart';

/// 三分構圖格線。
class RuleOfThirdsPainter extends CustomPainter {
  const RuleOfThirdsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(RuleOfThirdsPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 姿勢骨架導引：簡化的火柴人（頭、軀幹、雙臂、雙腿）。
///
/// 座標取自草稿 B 的 120×170 骨架，依畫布等比縮放；之後接上姿勢模板時，
/// 改由模板的關鍵點產生同樣的線段即可。
class PoseSkeletonPainter extends CustomPainter {
  const PoseSkeletonPainter({required this.color, required this.shadowColor});

  final Color color;
  final Color shadowColor;

  /// 原始設計的座標系。
  static const designSize = Size(120, 170);

  static const _head = Offset(60, 22);
  static const _headRadius = 14.0;

  /// 每一段是一條折線。
  static const _limbs = <List<Offset>>[
    // 軀幹
    [Offset(60, 38), Offset(60, 90)],
    // 左臂（畫面左側）：肩、肘、手
    [Offset(60, 50), Offset(36, 70), Offset(46, 88)],
    // 右臂
    [Offset(60, 50), Offset(86, 66), Offset(78, 88)],
    // 左腿
    [Offset(60, 90), Offset(42, 150)],
    // 右腿：膝、腳
    [Offset(60, 90), Offset(70, 120), Offset(84, 150)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / designSize.width;
    canvas.save();
    canvas.scale(scale);

    final path = Path();
    for (final limb in _limbs) {
      path.moveTo(limb.first.dx, limb.first.dy);
      for (final point in limb.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
    }

    // 陰影讓白色骨架在亮天空與沙灘上都看得到。
    final shadow = Paint()
      ..color = shadowColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.save();
    canvas.translate(0, 1.5);
    canvas.drawPath(path, shadow);
    canvas.drawCircle(_head, _headRadius, shadow..style = PaintingStyle.fill);
    canvas.restore();

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, stroke);
    canvas.drawCircle(_head, _headRadius, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PoseSkeletonPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.shadowColor != shadowColor;
}

/// 構圖輔助線（#83）：依 [mode] 畫三分法交點、黃金螺旋、對角線、引導線、框中框或中心對稱。
///
/// [face] 是偵測到的鼻子位置（相機影格的正規化座標）與影格長寬比，三分法模式用來
/// 判斷臉是否在交點上（[onTarget] 由畫面端算好傳入，避免 painter 與回饋狀態不一致）。
class CompositionGuidePainter extends CustomPainter {
  const CompositionGuidePainter({
    required this.mode,
    required this.color,
    required this.accent,
    this.face,
    this.frameAspectRatio,
    this.onTarget = false,
    this.spiralFlipped = false,
    this.showGrid = true,
  });

  final CompositionMode mode;
  final Color color;
  final Color accent;
  final Offset? face;
  final double? frameAspectRatio;
  final bool onTarget;
  final bool spiralFlipped;

  /// 三分法模式是否畫九宮格（設定頁可關，#94）；交點圓不受影響。
  final bool showGrid;

  /// 臉離交點小於畫面寬的這個比例就算「在交點上」。
  static const targetTolerance = 0.06;

  static List<Offset> thirdsIntersections(Size size) => [
    for (final fx in const [1 / 3, 2 / 3])
      for (final fy in const [1 / 3, 2 / 3])
        Offset(size.width * fx, size.height * fy),
  ];

  /// 臉（相機影格座標）投影到畫面後，離最近交點是否在容許範圍內。
  static bool faceOnThirds(Offset? face, double? aspect, Size size) {
    if (face == null || size.isEmpty) return false;
    final p = LivePoseSkeletonPainter.project(face.dx, face.dy, size, aspect);
    final limit = size.width * targetTolerance;
    return thirdsIntersections(size).any((c) => (c - p).distance <= limit);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (mode == CompositionMode.off || size.isEmpty) return;
    final thin = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final bold = Paint()
      ..color = accent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    switch (mode) {
      case CompositionMode.off:
        break;
      case CompositionMode.thirds:
        if (showGrid) _grid(canvas, size, thin);
        final r = size.width * 0.09;
        for (final c in thirdsIntersections(size)) {
          _dashedCircle(canvas, c, r, thin);
        }
        if (onTarget && face != null) {
          final p = LivePoseSkeletonPainter.project(
            face!.dx,
            face!.dy,
            size,
            frameAspectRatio,
          );
          final nearest = thirdsIntersections(size)
              .reduce((a, b) => (a - p).distance <= (b - p).distance ? a : b);
          canvas.drawCircle(nearest, r, bold);
        }
      case CompositionMode.goldenSpiral:
        _spiral(canvas, size, thin, bold);
      case CompositionMode.diagonal:
        _dashedLine(canvas, Offset.zero, Offset(size.width, size.height), thin);
        _dashedLine(
          canvas,
          Offset(size.width, 0),
          Offset(0, size.height),
          thin,
        );
        _dashedCircle(
          canvas,
          size.center(Offset.zero),
          size.width * 0.14,
          thin,
        );
      case CompositionMode.leadingLines:
        final vanish = Offset(size.width / 2, size.height / 3);
        _dashedLine(canvas, Offset(0, size.height), vanish, thin);
        _dashedLine(canvas, Offset(size.width, size.height), vanish, thin);
        _dashedLine(canvas, Offset(0, size.height * 0.62), vanish, thin);
        _dashedLine(
          canvas,
          Offset(size.width, size.height * 0.62),
          vanish,
          thin,
        );
        _dashedCircle(canvas, vanish, size.width * 0.1, bold);
      case CompositionMode.frameInFrame:
        final outer = Rect.fromCenter(
          center: size.center(Offset.zero),
          width: size.width * 0.72,
          height: size.height * 0.56,
        );
        final inner = outer.deflate(size.width * 0.1);
        _dashedRect(canvas, outer, thin);
        _dashedRect(canvas, inner, bold);
      case CompositionMode.centerSymmetry:
        _dashedLine(
          canvas,
          Offset(size.width / 2, 0),
          Offset(size.width / 2, size.height),
          bold,
        );
        _dashedLine(
          canvas,
          Offset(0, size.height / 2),
          Offset(size.width, size.height / 2),
          thin,
        );
        _dashedCircle(
          canvas,
          size.center(Offset.zero),
          size.width * 0.16,
          thin,
        );
    }
  }

  void _grid(Canvas canvas, Size size, Paint paint) {
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(
        Offset(size.width * i / 3, 0),
        Offset(size.width * i / 3, size.height),
        paint,
      );
      canvas.drawLine(
        Offset(0, size.height * i / 3),
        Offset(size.width, size.height * i / 3),
        paint,
      );
    }
  }

  void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 10.0, gap = 7.0;
    final total = (b - a).distance;
    if (total == 0) return;
    final dir = (b - a) / total;
    var t = 0.0;
    while (t < total) {
      final end = (t + dash).clamp(0.0, total);
      canvas.drawLine(a + dir * t, a + dir * end, paint);
      t += dash + gap;
    }
  }

  void _dashedRect(Canvas canvas, Rect r, Paint paint) {
    _dashedLine(canvas, r.topLeft, r.topRight, paint);
    _dashedLine(canvas, r.topRight, r.bottomRight, paint);
    _dashedLine(canvas, r.bottomRight, r.bottomLeft, paint);
    _dashedLine(canvas, r.bottomLeft, r.topLeft, paint);
  }

  void _dashedCircle(Canvas canvas, Offset c, double r, Paint paint) {
    const segments = 24;
    for (var i = 0; i < segments; i += 2) {
      final path = Path()
        ..addArc(
          Rect.fromCircle(center: c, radius: r),
          i * 2 * math.pi / segments,
          2 * math.pi / segments,
        );
      canvas.drawPath(path, paint);
    }
  }

  /// 費氏螺旋：從大矩形一路切半，每格畫四分之一圓弧。
  void _spiral(Canvas canvas, Size size, Paint thin, Paint bold) {
    var rect = Offset.zero & size;
    final path = Path();
    var dirIndex = 0;
    for (var i = 0; i < 8; i++) {
      final horizontal = rect.width >= rect.height;
      final square = horizontal
          ? (dirIndex.isEven
                ? Rect.fromLTWH(rect.left, rect.top, rect.height, rect.height)
                : Rect.fromLTWH(
                    rect.right - rect.height,
                    rect.top,
                    rect.height,
                    rect.height,
                  ))
          : (dirIndex.isEven
                ? Rect.fromLTWH(
                    rect.left,
                    rect.bottom - rect.width,
                    rect.width,
                    rect.width,
                  )
                : Rect.fromLTWH(rect.left, rect.top, rect.width, rect.width));
      canvas.drawRect(square, thin);
      final startAngle = switch (i % 4) {
        0 => math.pi,
        1 => -math.pi / 2,
        2 => 0.0,
        _ => math.pi / 2,
      };
      path.addArc(square, startAngle, math.pi / 2);
      rect = horizontal
          ? (dirIndex.isEven
                ? Rect.fromLTRB(square.right, rect.top, rect.right, rect.bottom)
                : Rect.fromLTRB(rect.left, rect.top, square.left, rect.bottom))
          : (dirIndex.isEven
                ? Rect.fromLTRB(rect.left, rect.top, rect.right, square.top)
                : Rect.fromLTRB(
                    rect.left,
                    square.bottom,
                    rect.right,
                    rect.bottom,
                  ));
      dirIndex++;
    }
    if (spiralFlipped) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawPath(path, bold);
    if (spiralFlipped) canvas.restore();
  }

  @override
  bool shouldRepaint(CompositionGuidePainter old) =>
      old.mode != mode ||
      old.face != face ||
      old.onTarget != onTarget ||
      old.spiralFlipped != spiralFlipped ||
      old.showGrid != showGrid ||
      old.color != color ||
      old.accent != accent ||
      old.frameAspectRatio != frameAspectRatio;
}
