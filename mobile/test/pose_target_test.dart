import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:posego/features/capture/pose_target.dart';
import 'package:posego/shared/poses/pose_landmarks.dart';

/// 只填指定索引的 33 點關鍵點，其餘不可見。
PoseLandmarks landmarksOf(
  Map<int, Offset> visible, {
  Map<int, double> visibility = const {},
}) => PoseLandmarks(
  [for (var i = 0; i < 33; i++) visible[i] ?? Offset.zero],
  [
    for (var i = 0; i < 33; i++)
      visibility[i] ?? (visible.containsKey(i) ? 1.0 : 0.0),
  ],
);

Rect boundsOf(Iterable<Offset> points) {
  var r = Rect.fromLTRB(
    points.first.dx,
    points.first.dy,
    points.first.dx,
    points.first.dy,
  );
  for (final p in points) {
    r = Rect.fromLTRB(
      p.dx < r.left ? p.dx : r.left,
      p.dy < r.top ? p.dy : r.top,
      p.dx > r.right ? p.dx : r.right,
      p.dy > r.bottom ? p.dy : r.bottom,
    );
  }
  return r;
}

void main() {
  const canvas = Size(120, 170);
  const innerW = 120 * (1 - 2 * PoseTargetGeometry.inset);
  const innerH = 170 * (1 - 2 * PoseTargetGeometry.inset);

  // 一個站姿：肩、髖、膝、踝與鼻子。
  Map<int, Offset> standing({Offset shift = Offset.zero, double scale = 1}) {
    Offset o(double x, double y) => Offset(x, y) * scale + shift;
    return {
      PoseLandmarks.nose: o(0.10, 0.10),
      PoseLandmarks.leftShoulder: o(0.08, 0.20),
      PoseLandmarks.rightShoulder: o(0.12, 0.20),
      PoseLandmarks.leftHip: o(0.09, 0.40),
      PoseLandmarks.rightHip: o(0.11, 0.40),
      PoseLandmarks.leftKnee: o(0.09, 0.55),
      PoseLandmarks.rightKnee: o(0.11, 0.55),
      PoseLandmarks.leftAnkle: o(0.09, 0.70),
      PoseLandmarks.rightAnkle: o(0.11, 0.70),
    };
  }

  group('PoseTargetGeometry.fit', () {
    test('外框置中：示範照裡偏左下的人，目標外框中心仍在畫布中心', () {
      final shape = PoseTargetGeometry.fit(
        landmarksOf(standing(shift: const Offset(0.0, 0.2))),
        canvas,
      )!;
      final b = boundsOf(shape.points);
      expect(b.center.dx, closeTo(canvas.width / 2, 1e-6));
      expect(b.center.dy, closeTo(canvas.height / 2, 1e-6));
    });

    test('人在示範照裡偏小或偏移，結果相同（不受構圖影響）', () {
      final a = PoseTargetGeometry.fit(landmarksOf(standing()), canvas)!;
      final b = PoseTargetGeometry.fit(
        landmarksOf(standing(scale: 0.5, shift: const Offset(0.4, 0.3))),
        canvas,
      )!;
      expect(b.segments.length, a.segments.length);
      for (var i = 0; i < a.segments.length; i++) {
        expect(b.segments[i].$1.dx, closeTo(a.segments[i].$1.dx, 1e-6));
        expect(b.segments[i].$1.dy, closeTo(a.segments[i].$1.dy, 1e-6));
      }
    });

    test('高瘦的人依高度縮放：外框高度 = 畫布高度扣掉上下留白', () {
      final shape = PoseTargetGeometry.fit(landmarksOf(standing()), canvas)!;
      final b = boundsOf(shape.points);
      expect(b.height, closeTo(innerH, 1e-6));
      expect(b.width, lessThan(innerW));
    });

    test('寬扁的人依寬度縮放：外框寬度 = 畫布寬度扣掉左右留白', () {
      final shape = PoseTargetGeometry.fit(
        landmarksOf({
          PoseLandmarks.leftShoulder: const Offset(0.1, 0.5),
          PoseLandmarks.leftHip: const Offset(0.5, 0.52),
          PoseLandmarks.leftKnee: const Offset(0.7, 0.5),
          PoseLandmarks.leftAnkle: const Offset(0.9, 0.55),
        }),
        canvas,
      )!;
      final b = boundsOf(shape.points);
      expect(b.width, closeTo(innerW, 1e-6));
      expect(b.height, lessThan(innerH));
    });

    test('等比縮放：長寬比與原關鍵點相同', () {
      final lm = landmarksOf(standing());
      final shape = PoseTargetGeometry.fit(lm, canvas)!;
      final src = boundsOf([for (final i in standing().keys) lm.points[i]]);
      final dst = boundsOf(shape.points);
      expect(dst.width / dst.height, closeTo(src.width / src.height, 1e-6));
    });

    test('可見度低於門檻的點不畫對應線段', () {
      final full = PoseTargetGeometry.fit(landmarksOf(standing()), canvas)!;
      final lowKnee = PoseTargetGeometry.fit(
        landmarksOf(standing(), visibility: {PoseLandmarks.leftKnee: 0.1}),
        canvas,
      )!;
      // 左膝不可見：少掉 髖-膝、膝-踝 兩段。
      expect(lowKnee.segments.length, full.segments.length - 2);
    });

    test('鼻子不可見時沒有頭', () {
      final shape = PoseTargetGeometry.fit(
        landmarksOf(standing(), visibility: {PoseLandmarks.nose: 0.0}),
        canvas,
      )!;
      expect(shape.head, isNull);
    });

    test('沒有任何可畫的線段時回傳 null', () {
      expect(PoseTargetGeometry.fit(landmarksOf({}), canvas), isNull);
      expect(
        PoseTargetGeometry.fit(
          landmarksOf({PoseLandmarks.nose: const Offset(0.5, 0.5)}),
          canvas,
        ),
        isNull,
      );
    });
  });
}
