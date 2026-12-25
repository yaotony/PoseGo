import 'package:flutter/material.dart';

import '../core/pose/pose_estimator.dart';
import '../pose/blazepose_topology.dart';

/// 在預覽上畫骨架。座標已由 estimator 轉成與預覽一致的 0–1 直立座標。
/// 低於 [threshold] 的關鍵點畫成空心灰點，連線省略。
class LandmarkPainter extends CustomPainter {
  LandmarkPainter({required this.frame, required this.threshold});

  final PoseFrame? frame;
  final double threshold;

  @override
  void paint(Canvas canvas, Size size) {
    final landmarks = frame?.landmarks;
    if (landmarks == null || landmarks.isEmpty) return;
    final byIndex = {for (final l in landmarks) l.index: l};
    Offset at(PoseLandmark l) => Offset(l.x * size.width, l.y * size.height);

    final bone = Paint()
      ..color = const Color(0xFF4FD1C5)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in BlazePose.connections) {
      final p = byIndex[a];
      final q = byIndex[b];
      if (p == null || q == null) continue;
      if (p.confidence < threshold || q.confidence < threshold) continue;
      canvas.drawLine(at(p), at(q), bone);
    }

    final good = Paint()..color = const Color(0xFFFFFFFF);
    final weak = Paint()
      ..color = const Color(0x99A0AEC0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final l in landmarks) {
      canvas.drawCircle(at(l), 4, l.confidence >= threshold ? good : weak);
    }
  }

  @override
  bool shouldRepaint(LandmarkPainter oldDelegate) =>
      oldDelegate.frame != frame || oldDelegate.threshold != threshold;
}
