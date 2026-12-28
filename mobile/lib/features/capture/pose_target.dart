import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_landmarks.dart';

/// 姿勢目標（#113）：拍攝畫面中央的白色骨架，由該姿勢示範照的關鍵點產生。
///
/// 只畫單人姿勢；多人姿勢的 landmarks.json 只有一個人的點，畫出來會誤導。
bool poseHasTarget(Pose pose) => pose.people <= 1;

/// 換算後的骨架，座標已落在畫布內。
class PoseTargetShape {
  const PoseTargetShape({
    required this.segments,
    required this.head,
    required this.headRadius,
  });

  final List<(Offset, Offset)> segments;

  /// 頭的圓心；鼻子不可見時為 null。
  final Offset? head;
  final double headRadius;

  /// 所有會畫出來的點（線段端點與頭心），測試用來驗證外框。
  Iterable<Offset> get points sync* {
    for (final (a, b) in segments) {
      yield a;
      yield b;
    }
    if (head != null) yield head!;
  }
}

/// 把關鍵點依外框等比縮放、置中到畫布內的換算。
class PoseTargetGeometry {
  const PoseTargetGeometry._();

  /// 可見度門檻，與詳情頁骨架一致。
  static const minVisibility = 0.3;

  /// 四邊各留的空白比例，頭與粗線才不會被裁掉。
  static const inset = 0.1;

  /// 頭半徑佔縮放後外框長邊的比例。
  static const headRatio = 0.08;

  // 每條折線的點索引；相鄰兩點都可見才畫。
  static const _chains = <List<int>>[
    [PoseLandmarks.leftShoulder, PoseLandmarks.rightShoulder],
    [
      PoseLandmarks.leftShoulder,
      PoseLandmarks.leftElbow,
      PoseLandmarks.leftWrist,
    ],
    [
      PoseLandmarks.rightShoulder,
      PoseLandmarks.rightElbow,
      PoseLandmarks.rightWrist,
    ],
    [PoseLandmarks.leftHip, PoseLandmarks.rightHip],
    [PoseLandmarks.leftHip, PoseLandmarks.leftKnee, PoseLandmarks.leftAnkle],
    [PoseLandmarks.rightHip, PoseLandmarks.rightKnee, PoseLandmarks.rightAnkle],
  ];

  static Offset? _mid(PoseLandmarks lm, int a, int b) {
    final ok = [a, b].where((i) => lm.visibility[i] >= minVisibility).toList();
    if (ok.isEmpty) return null;
    final sum = ok.map((i) => lm.points[i]).reduce((x, y) => x + y);
    return sum / ok.length.toDouble();
  }

  /// 回傳放進 [size] 的骨架；沒有任何可畫的線段時回傳 null。
  static PoseTargetShape? fit(PoseLandmarks lm, Size size) {
    bool vis(int i) => lm.visibility[i] >= minVisibility;
    final raw = <(Offset, Offset)>[];
    for (final chain in _chains) {
      for (var i = 0; i + 1 < chain.length; i++) {
        if (vis(chain[i]) && vis(chain[i + 1])) {
          raw.add((lm.points[chain[i]], lm.points[chain[i + 1]]));
        }
      }
    }
    // 軀幹：肩中點到髖中點。
    final neck = _mid(
      lm,
      PoseLandmarks.leftShoulder,
      PoseLandmarks.rightShoulder,
    );
    final pelvis = _mid(lm, PoseLandmarks.leftHip, PoseLandmarks.rightHip);
    if (neck != null && pelvis != null) raw.add((neck, pelvis));
    if (raw.isEmpty) return null;

    final nose = vis(PoseLandmarks.nose) ? lm.points[PoseLandmarks.nose] : null;
    final all = [
      for (final (a, b) in raw) ...[a, b],
      ?nose,
    ];
    var left = all.first.dx, right = left;
    var top = all.first.dy, bottom = top;
    for (final p in all) {
      left = math.min(left, p.dx);
      right = math.max(right, p.dx);
      top = math.min(top, p.dy);
      bottom = math.max(bottom, p.dy);
    }
    final w = right - left, h = bottom - top;
    final innerW = size.width * (1 - 2 * inset);
    final innerH = size.height * (1 - 2 * inset);
    final scale = switch ((w > 0, h > 0)) {
      (true, true) => math.min(innerW / w, innerH / h),
      (true, false) => innerW / w,
      (false, true) => innerH / h,
      _ => 1.0,
    };
    final center = Offset((left + right) / 2, (top + bottom) / 2);
    final canvasCenter = Offset(size.width / 2, size.height / 2);
    Offset map(Offset p) => canvasCenter + (p - center) * scale;

    return PoseTargetShape(
      segments: [for (final (a, b) in raw) (map(a), map(b))],
      head: nose == null ? null : map(nose),
      headRadius: math.max(w, h) * scale * headRatio,
    );
  }
}

/// 畫姿勢目標：白色粗線、圓頭、模糊陰影，沿用原本固定火柴人的視覺。
class PoseTargetPainter extends CustomPainter {
  const PoseTargetPainter({
    required this.landmarks,
    required this.color,
    required this.shadowColor,
  });

  final PoseLandmarks landmarks;
  final Color color;
  final Color shadowColor;

  /// 原設計 120 寬畫布上的線寬，依畫布寬度等比換算。
  static const _designWidth = 120.0, _designStroke = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = PoseTargetGeometry.fit(landmarks, size);
    if (shape == null) return;
    final strokeWidth = _designStroke * size.width / _designWidth;
    final path = Path();
    for (final (a, b) in shape.segments) {
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    }
    final headRadius = math.max(shape.headRadius, strokeWidth / 2);

    final shadow = Paint()
      ..color = shadowColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.save();
    canvas.translate(0, 1.5);
    canvas.drawPath(path, shadow);
    if (shape.head != null) {
      canvas.drawCircle(
        shape.head!,
        headRadius,
        shadow..style = PaintingStyle.fill,
      );
    }
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (shape.head != null) {
      canvas.drawCircle(shape.head!, headRadius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(PoseTargetPainter old) =>
      old.landmarks != landmarks ||
      old.color != color ||
      old.shadowColor != shadowColor;
}
