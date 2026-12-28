import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/pose/mediapipe_pose_estimator.dart';
import 'package:posego/core/pose/pose_detection_thresholds.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/core/pose/pose_landmarker_backend.dart';
import 'package:posego/features/capture/live_pose_coach_controller.dart';

import 'helpers/pose_fakes.dart';

PoseFrame _empty() =>
    PoseFrame(landmarks: const [], timestamp: DateTime.utc(2026, 12, 25));

void main() {
  late ControllablePoseEstimator estimator;
  late ValueNotifier<bool> enabled;

  LivePoseCoachController build() => LivePoseCoachController(
    estimator: estimator,
    enabled: enabled,
    warmUpTicks: 1,
    windowTicks: 2,
    minFps: 8,
  );

  setUp(() {
    estimator = ControllablePoseEstimator();
    enabled = ValueNotifier(true);
  });

  /// 在 [seconds] 秒內每秒送 [perSecond] 個畫面。
  Future<void> feed(WidgetTester tester, int perSecond, int seconds) async {
    for (var s = 0; s < seconds; s++) {
      for (var i = 0; i < perSecond; i++) {
        estimator.emit(_empty());
      }
      await tester.pump(const Duration(seconds: 1));
    }
  }

  testWidgets('相機開好才開始辨識，關掉相機就停止', (tester) async {
    final controller = build();
    expect(controller.status, LiveCoachStatus.inactive);
    expect(estimator.startCalls, 0);

    controller.setActive(true);
    await tester.pump();
    expect(controller.status, LiveCoachStatus.running);
    expect(estimator.startCalls, 1);

    controller.setActive(false);
    await tester.pump();
    expect(controller.status, LiveCoachStatus.inactive);
    expect(estimator.stopCalls, 1);
    controller.dispose();
  });

  testWidgets('偵測到人時保留最新骨架，沒偵測到人時清掉', (tester) async {
    final controller = build()..setActive(true);
    await tester.pump();
    final pose = standingPoseFrame();
    estimator.emit(pose);
    expect(controller.frame, same(pose));
    estimator.emit(_empty());
    expect(controller.frame, isNull);
    controller.setActive(false);
    controller.dispose();
  });

  testWidgets('處理速度足夠時持續辨識', (tester) async {
    final controller = build()..setActive(true);
    await tester.pump();
    await feed(tester, 15, 5);
    expect(controller.status, LiveCoachStatus.running);
    controller.setActive(false);
    controller.dispose();
  });

  testWidgets('暖機後平均低於門檻：暫停並停止 estimator', (tester) async {
    final controller = build()..setActive(true);
    await tester.pump();
    await feed(tester, 5, 3);
    expect(controller.status, LiveCoachStatus.tooSlow);
    expect(controller.status.isPaused, isTrue);
    expect(estimator.stopCalls, 1);
    // 降級後不會因為相機重開而自動恢復。
    controller
      ..setActive(false)
      ..setActive(true);
    await tester.pump();
    expect(estimator.startCalls, 1);
    controller.dispose();
  });

  testWidgets('暖機期間的低速不算', (tester) async {
    final controller = LivePoseCoachController(
      estimator: estimator,
      enabled: enabled,
      warmUpTicks: 3,
      windowTicks: 2,
    )..setActive(true);
    await tester.pump();
    await feed(tester, 0, 3);
    expect(controller.status, LiveCoachStatus.running);
    controller.setActive(false);
    controller.dispose();
  });

  testWidgets('start 失敗：顯示暫停（unavailable）', (tester) async {
    final failing = FailingPoseEstimator();
    final controller = LivePoseCoachController(
      estimator: failing,
      enabled: enabled,
    )..setActive(true);
    await tester.pump();
    expect(controller.status, LiveCoachStatus.unavailable);
    expect(failing.startCalls, 1);
    controller.dispose();
  });

  testWidgets('辨識中出錯：暫停並停止 estimator', (tester) async {
    final controller = build()..setActive(true);
    await tester.pump();
    estimator.fail(StateError('模型錯誤'));
    await tester.pump();
    expect(controller.status, LiveCoachStatus.unavailable);
    expect(estimator.stopCalls, 1);
    controller.dispose();
  });

  testWidgets('使用者關閉即時教練：停止且不再啟動；重新開啟後恢復', (tester) async {
    final controller = build()..setActive(true);
    await tester.pump();
    enabled.value = false;
    await tester.pump();
    expect(controller.status, LiveCoachStatus.off);
    expect(estimator.stopCalls, 1);

    enabled.value = true;
    await tester.pump();
    expect(controller.status, LiveCoachStatus.running);
    expect(estimator.startCalls, 2);
    controller.setActive(false);
    controller.dispose();
  });

  testWidgets('一開始就關閉時不載入模型', (tester) async {
    enabled.value = false;
    final controller = build()..setActive(true);
    await tester.pump();
    expect(controller.status, LiveCoachStatus.off);
    expect(estimator.startCalls, 0);
    controller.dispose();
  });

  testWidgets('dispose 時停止 estimator', (tester) async {
    final controller = build()..setActive(true);
    await tester.pump();
    controller.dispose();
    await tester.pump();
    expect(estimator.stopCalls, 1);
  });

  testWidgets('畫面沒有人時 MediaPipe 的誤判骨架不會成為最新骨架（#114）', (tester) async {
    final source = FakeFrameSource();
    final backend = FakePoseBackend();
    final real = MediaPipePoseEstimator(
      source: source,
      platform: TargetPlatform.iOS,
      createBackend: () => backend,
    );
    final controller = LivePoseCoachController(
      estimator: real,
      enabled: enabled,
    )..setActive(true);
    await tester.pump();
    expect(controller.status, LiveCoachStatus.running);

    var notified = 0;
    controller.addListener(() => notified++);
    void detect(List<List<RawPoseLandmark>> pose) {
      source.push(fakeCameraFrame(width: 640, height: 640));
      backend.emit(backend.detections.length - 1, pose);
    }

    for (var i = 0; i < 10; i++) {
      detect([paperFalsePositiveRaw()]);
      await tester.pump();
      expect(controller.frame, isNull);
    }
    expect(notified, greaterThan(0), reason: '畫面仍照常送達（量測處理速度）');

    for (var i = 0; i < kPersonRequiredConsecutiveFrames; i++) {
      detect([standingPersonRaw()]);
      await tester.pump();
    }
    expect(controller.frame, isNotNull);

    detect([paperFalsePositiveRaw()]);
    await tester.pump();
    expect(controller.frame, isNull);

    controller.setActive(false);
    controller.dispose();
    unawaited(real.dispose());
    await tester.pump();
  });
}
