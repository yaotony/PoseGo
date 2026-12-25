import 'package:flutter/material.dart';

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
