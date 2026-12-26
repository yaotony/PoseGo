import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/pose/blazepose_topology.dart';
import 'package:posego/core/pose/coach/coach_cue.dart';
import 'package:posego/core/pose/coach/pose_coach.dart';
import 'package:posego/core/pose/coach/pose_frame_points.dart';
import 'package:posego/core/pose/coach/pose_matcher.dart';
import 'package:posego/core/pose/coach/pose_reference.dart';

import '../helpers/coach_fakes.dart';

/// 畫面間隔約 30 FPS。
const _frame = Duration(milliseconds: 33);

final _t0 = DateTime.utc(2026, 12, 25, 12);

/// 以 30 FPS 連續餵 [count] 個相同畫面，回傳最後顯示的提示與下一個時間點。
(CoachCue?, DateTime) feed(
  PoseCoach coach,
  BodyPoints? points, {
  required DateTime from,
  int count = 12,
}) {
  CoachCue? cue;
  var t = from;
  for (var i = 0; i < count; i++) {
    cue = coach.update(points, t);
    t = t.add(_frame);
  }
  return (cue, t);
}

/// 「靠牆張手」照做的關節角度。
BodyPoints wallArmsUp({
  double leftShoulder = 148,
  double rightShoulder = 148,
  double leftElbow = 172,
  double rightElbow = 172,
  double scale = 0.3,
  double legScale = 1,
  bool swapSides = false,
}) => poseFromAngles(
  leftShoulder: leftShoulder,
  rightShoulder: rightShoulder,
  leftElbow: leftElbow,
  rightElbow: rightElbow,
  leftHip: 176,
  rightHip: 176,
  leftKnee: 174,
  rightKnee: 174,
  scale: scale,
  legScale: legScale,
  swapSides: swapSides,
);

void main() {
  group('關節角度量測', () {
    test('固定關鍵點量出的角度等於輸入值', () {
      final points = poseFromAngles(leftShoulder: 120, rightElbow: 60);
      final matcher = PoseMatcher(
        referenceOf({CoachJoint.leftShoulder: 0, CoachJoint.rightElbow: 0}),
      );
      final eval = matcher.evaluate(points);
      final values = {for (final r in eval.readings) r.check.joint: r.value};
      expect(values[CoachJoint.leftShoulder], closeTo(120, 1e-6));
      expect(values[CoachJoint.rightElbow], closeTo(60, 1e-6));
    });

    test('畫面寬高比：先把 x 乘回寬高比，角度不被非正方形畫面壓扁', () {
      final points = poseFromAngles(leftShoulder: 45);
      final frame = frameOf(points, timestamp: _t0, aspectRatio: 0.75);
      final restored = bodyPointsFromFrame(
        frame,
        threshold: 0.5,
        aspectRatio: 0.75,
      );
      final squashed = bodyPointsFromFrame(frame, threshold: 0.5);
      final (a, b, c) = CoachJoint.leftShoulder.landmarks;
      expect(
        jointAngle(restored[a], restored[b], restored[c]),
        closeTo(45, 1e-6),
      );
      expect(
        jointAngle(squashed[a], squashed[b], squashed[c]),
        isNot(closeTo(45, 1)),
      );
    });

    test('低於信心門檻的關鍵點不納入', () {
      final frame = frameOf(poseFromAngles(), timestamp: _t0, confidence: 0.3);
      expect(bodyPointsFromFrame(frame, threshold: 0.5), isEmpty);
    });
  });

  group('參考姿勢：靠牆張手（assets）', () {
    late PoseReference reference;
    setUp(() => reference = loadReviewedReferenceAsset('wall-arms-up'));

    test('照做時顯示「姿勢到位」', () {
      final coach = PoseCoach(reference);
      final (cue, _) = feed(coach, wallArmsUp(), from: _t0);
      expect(cue, CoachCue.poseMatched);
    });

    test('左手放太低時提示「左手臂再抬高一點」', () {
      final coach = PoseCoach(reference);
      final (cue, _) = feed(coach, wallArmsUp(leftShoulder: 95), from: _t0);
      expect(cue, CoachCue.raiseLeftArm);
    });

    test('右手肘太彎時提示「右手肘再伸直一點」', () {
      final coach = PoseCoach(reference);
      final (cue, _) = feed(coach, wallArmsUp(rightElbow: 110), from: _t0);
      expect(cue, CoachCue.straightenRightElbow);
    });

    test('同時有兩項偏差時只提示偏差最大的一項', () {
      final coach = PoseCoach(reference);
      final (cue, _) = feed(
        coach,
        // 左肩差 58 度（超出容差 38 度），右手肘差 32 度（超出 12 度）。
        wallArmsUp(leftShoulder: 90, rightElbow: 138),
        from: _t0,
      );
      expect(cue, CoachCue.raiseLeftArm);
    });

    test('對站的遠近與身高不敏感：縮放、平移、腿長 1.3 倍結果相同', () {
      for (final points in [
        wallArmsUp(scale: 0.12),
        wallArmsUp(scale: 0.45),
        wallArmsUp(legScale: 1.3),
        wallArmsUp(legScale: 0.8),
      ]) {
        final (cue, _) = feed(PoseCoach(reference), points, from: _t0);
        expect(cue, CoachCue.poseMatched);
      }
      final (far, _) = feed(
        PoseCoach(reference),
        wallArmsUp(leftShoulder: 95, scale: 0.12),
        from: _t0,
      );
      expect(far, CoachCue.raiseLeftArm);
    });

    test('主要關節不在畫面裡時提示「讓全身都進到畫面裡」', () {
      final coach = PoseCoach(reference);
      final points = without(wallArmsUp(), [
        BlazePose.leftKnee,
        BlazePose.rightKnee,
        BlazePose.leftAnkle,
        BlazePose.rightAnkle,
      ]);
      final (cue, _) = feed(coach, points, from: _t0);
      expect(cue, CoachCue.stepIntoFrame);
    });

    test('沒偵測到人時不顯示提示', () {
      final coach = PoseCoach(reference);
      final (cue, _) = feed(coach, null, from: _t0);
      expect(cue, isNull);
    });
  });

  group('左右鏡像（指向遠方：一手平舉、一手扶肩帶）', () {
    late PoseReference reference;
    setUp(() => reference = loadReviewedReferenceAsset('mountain-point-far'));

    BodyPoints pointing({double pointShoulder = 100, bool swapSides = false}) =>
        poseFromAngles(
          leftShoulder: pointShoulder,
          leftElbow: 170,
          rightShoulder: 25,
          rightElbow: 55,
          leftKnee: 172,
          rightKnee: 172,
          leftHip: 176,
          rightHip: 176,
          swapSides: swapSides,
        );

    test('用左手或右手指都算到位', () {
      for (final swap in [false, true]) {
        final coach = PoseCoach(reference);
        final (cue, _) = feed(coach, pointing(swapSides: swap), from: _t0);
        expect(cue, CoachCue.poseMatched, reason: 'swapSides: $swap');
        expect(coach.mirrored, swap);
      }
    });

    test('改用右手指但手太低：提示指的是右手', () {
      final coach = PoseCoach(reference);
      final (cue, _) = feed(
        coach,
        pointing(pointShoulder: 55, swapSides: true),
        from: _t0,
      );
      expect(cue, CoachCue.raiseRightArm);
    });

    test('不接受鏡像的參考姿勢只比原本的左右', () {
      final strict = PoseReference(
        slug: reference.slug,
        reviewed: true,
        reviewedBy: 'test',
        reviewedAt: '2026-12-25',
        mirrorable: false,
        angles: reference.angles,
        spans: reference.spans,
      );
      final coach = PoseCoach(strict);
      final (cue, _) = feed(coach, pointing(swapSides: true), from: _t0);
      expect(cue, isNot(CoachCue.poseMatched));
      expect(coach.mirrored, isFalse);
    });
  });

  group('遲滯：避免提示閃爍', () {
    final reference = referenceOf({
      CoachJoint.leftShoulder: 90,
      CoachJoint.rightShoulder: 90,
      CoachJoint.leftElbow: 170,
      CoachJoint.rightElbow: 170,
    }, mirrorable: false);

    BodyPoints arms({
      double left = 90,
      double right = 90,
      double leftElbow = 170,
    }) => poseFromAngles(
      leftShoulder: left,
      rightShoulder: right,
      leftElbow: leftElbow,
      rightElbow: 170,
    );

    test('新提示要穩定 250 ms 才出現', () {
      final coach = PoseCoach(reference);
      final low = arms(left: 40);
      expect(coach.update(low, _t0), isNull);
      expect(
        coach.update(low, _t0.add(const Duration(milliseconds: 200))),
        isNull,
      );
      expect(
        coach.update(low, _t0.add(const Duration(milliseconds: 260))),
        CoachCue.raiseLeftArm,
      );
    });

    test('偶發一兩個雜訊畫面不會換掉正在顯示的提示', () {
      final coach = PoseCoach(reference);
      var (cue, t) = feed(coach, arms(left: 40), from: _t0);
      expect(cue, CoachCue.raiseLeftArm);
      // 兩個畫面誤判成手肘很彎，接著又回到原狀。
      for (var i = 0; i < 2; i++) {
        cue = coach.update(arms(left: 40, leftElbow: 60), t);
        t = t.add(_frame);
        expect(cue, CoachCue.raiseLeftArm);
      }
      (cue, t) = feed(coach, arms(left: 40), from: t);
      expect(cue, CoachCue.raiseLeftArm);
    });

    test('偏差在容差邊界來回時，提示不會在「要調整」與「到位」之間跳動', () {
      final coach = PoseCoach(reference);
      var (cue, t) = feed(coach, arms(left: 40), from: _t0);
      expect(cue, CoachCue.raiseLeftArm);
      // 左肩在 69 與 71 度之間抖動（容差 20：邊界是 70 度）。
      for (var i = 0; i < 40; i++) {
        cue = coach.update(arms(left: i.isEven ? 69 : 71), t);
        t = t.add(_frame);
        expect(cue, CoachCue.raiseLeftArm, reason: 'frame $i');
      }
      // 確實做到（回到容差 85% 以內）才換成到位。
      (cue, t) = feed(coach, arms(left: 80), from: t);
      expect(cue, CoachCue.poseMatched);
    });

    test('到位後小幅晃動不會離開到位，明顯跑掉才重新提示', () {
      final coach = PoseCoach(reference);
      var (cue, t) = feed(coach, arms(), from: _t0);
      expect(cue, CoachCue.poseMatched);
      // 偏差 24 度（容差 1.2 倍）：仍在到位的遲滯範圍內。
      (cue, t) = feed(coach, arms(left: 66), from: t);
      expect(cue, CoachCue.poseMatched);
      // 偏差 35 度（容差 1.75 倍）：離開到位。
      (cue, t) = feed(coach, arms(left: 55), from: t);
      expect(cue, CoachCue.raiseLeftArm);
    });

    test('別項要明顯更嚴重才插隊，避免兩項差不多時來回切換', () {
      final coach = PoseCoach(reference);
      var (cue, t) = feed(coach, arms(left: 40), from: _t0);
      expect(cue, CoachCue.raiseLeftArm);
      // 右肩偏差略大於左肩（超出 32 對 30 度）：維持原提示。
      (cue, t) = feed(coach, arms(left: 40, right: 38), from: t);
      expect(cue, CoachCue.raiseLeftArm);
      // 右肩偏差遠大於左肩：換成右肩。
      (cue, t) = feed(coach, arms(left: 60, right: 10), from: t);
      expect(cue, CoachCue.raiseRightArm);
    });

    test('左右對應有黏著，對稱姿勢的小雜訊不會讓提示在左右之間跳', () {
      final mirrorable = referenceOf({
        CoachJoint.leftShoulder: 120,
        CoachJoint.rightShoulder: 60,
      });
      final coach = PoseCoach(mirrorable);
      var (cue, t) = feed(
        coach,
        poseFromAngles(leftShoulder: 90, rightShoulder: 90),
        from: _t0,
      );
      final first = coach.mirrored;
      for (var i = 0; i < 20; i++) {
        coach.update(
          poseFromAngles(
            leftShoulder: i.isEven ? 91 : 89,
            rightShoulder: i.isEven ? 89 : 91,
          ),
          t,
        );
        t = t.add(_frame);
        expect(coach.mirrored, first, reason: 'frame $i');
      }
      expect(cue, isNotNull);
    });

    test('reset 清掉提示與遲滯狀態', () {
      final coach = PoseCoach(reference);
      final (cue, _) = feed(coach, arms(left: 40), from: _t0);
      expect(cue, CoachCue.raiseLeftArm);
      coach.reset();
      expect(coach.cue, isNull);
      expect(coach.mirrored, isNull);
    });
  });

  test('比對耗時：固定輸入 1000 個畫面遠低於 500 ms', () {
    final reference = loadReviewedReferenceAsset('landmark-arms-cross');
    final coach = PoseCoach(reference);
    final points = [
      wallArmsUp(),
      wallArmsUp(leftShoulder: 60),
      poseFromAngles(leftShoulder: 20, rightShoulder: 25),
    ];
    // 暖機，避免把 JIT 編譯時間算進去。
    feed(coach, points.first, from: _t0, count: 50);
    final stopwatch = Stopwatch()..start();
    var t = _t0;
    for (var i = 0; i < 1000; i++) {
      coach.update(points[i % points.length], t);
      t = t.add(_frame);
    }
    stopwatch.stop();
    final perFrameMs = stopwatch.elapsedMicroseconds / 1000 / 1000;
    // 每個畫面的比對時間要遠小於 500 ms 的回饋延遲預算（實測約數微秒）。
    expect(stopwatch.elapsedMilliseconds, lessThan(500));
    expect(perFrameMs, lessThan(5));
    // ignore: avoid_print
    print('PoseCoach.update 平均 ${perFrameMs.toStringAsFixed(4)} ms／畫面');
  });
}
