import 'package:flutter/material.dart';

import 'pose_landmarks.dart';

/// 在示範照上畫骨架（#81）：關節畫點、連線畫線，可見度低的點不畫。
class PoseLandmarkPainter extends CustomPainter {
  const PoseLandmarkPainter({
    required this.landmarks,
    required this.color,
    this.strokeWidth = 3,
  });

  final PoseLandmarks landmarks;
  final Color color;
  final double strokeWidth;

  Offset _at(int i, Size size) => Offset(
    landmarks.points[i].dx * size.width,
    landmarks.points[i].dy * size.height,
  );

  bool _visible(int i) => landmarks.visibility[i] >= 0.3;

  @override
  void paint(Canvas canvas, Size size) {
    final halo = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..strokeWidth = strokeWidth + 3
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in PoseLandmarks.connections) {
      if (!_visible(a) || !_visible(b)) continue;
      canvas.drawLine(_at(a, size), _at(b, size), halo);
      canvas.drawLine(_at(a, size), _at(b, size), line);
    }
    final dot = Paint()..color = color;
    final dotHalo = Paint()..color = Colors.black.withValues(alpha: 0.45);
    for (final i in const [0, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28]) {
      if (!_visible(i)) continue;
      canvas.drawCircle(_at(i, size), strokeWidth + 2.5, dotHalo);
      canvas.drawCircle(_at(i, size), strokeWidth + 1, dot);
    }
  }

  @override
  bool shouldRepaint(PoseLandmarkPainter old) =>
      old.landmarks != landmarks ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}

/// 示範照的局部放大：把 [region]（正規化）放大填滿方框，用來看某個部位怎麼擺。
class PoseRegionZoom extends StatelessWidget {
  const PoseRegionZoom({
    super.key,
    required this.image,
    required this.region,
    required this.imageAspect,
    this.size = 76,
  });

  /// 完整的示範照（通常是 [Image.asset]），會被放大裁切。
  final Widget image;
  final Rect region;

  /// 示範照寬高比（寬／高）。
  final double imageAspect;
  final double size;

  @override
  Widget build(BuildContext context) {
    // 讓 region 填滿方框：先算需要的圖片高度，再依比例算寬，取較大者。
    var childH = size / region.height;
    var childW = childH * imageAspect;
    if (childW * region.width < size) {
      childW = size / region.width;
      childH = childW / imageAspect;
    }
    // 把 region 的中心對到方框中心。
    final dx = size / 2 - region.center.dx * childW;
    final dy = size / 2 - region.center.dy * childH;
    return SizedBox(
      width: size,
      height: size,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: dx,
              top: dy,
              width: childW,
              height: childH,
              child: image,
            ),
          ],
        ),
      ),
    );
  }
}

/// 構圖輔助疊圖：九宮格、建議的畫面下緣（綠線）與水平線建議位置（上三分之一）。
class FramingGuidePainter extends CustomPainter {
  const FramingGuidePainter({
    required this.gridColor,
    required this.lineColor,
    this.cutY,
    this.showHorizon = false,
  });

  final Color gridColor;
  final Color lineColor;

  /// 建議的畫面下緣（正規化 y），null 時不畫。
  final double? cutY;
  final bool showHorizon;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 1; i <= 2; i++) {
      canvas.drawLine(
        Offset(size.width * i / 3, 0),
        Offset(size.width * i / 3, size.height),
        grid,
      );
      canvas.drawLine(
        Offset(0, size.height * i / 3),
        Offset(size.width, size.height * i / 3),
        grid,
      );
    }
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    if (cutY != null) {
      final y = (cutY!.clamp(0.0, 1.0)) * size.height;
      _dashed(canvas, Offset(0, y), Offset(size.width, y), line);
    }
    if (showHorizon) {
      final y = size.height / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 10.0, gap = 6.0;
    var x = a.dx;
    while (x < b.dx) {
      final end = (x + dash) < b.dx ? x + dash : b.dx;
      canvas.drawLine(Offset(x, a.dy), Offset(end, a.dy), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(FramingGuidePainter old) =>
      old.cutY != cutY ||
      old.showHorizon != showHorizon ||
      old.gridColor != gridColor ||
      old.lineColor != lineColor;
}
