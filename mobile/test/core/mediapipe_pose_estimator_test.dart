import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/pose/blazepose_topology.dart';
import 'package:posego/core/pose/mediapipe_pose_estimator.dart';
import 'package:posego/core/pose/person_presence_filter.dart';
import 'package:posego/core/pose/pose_detection_thresholds.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/core/pose/pose_landmarker_backend.dart';

import '../helpers/pose_fakes.dart';

void main() {
  late FakeFrameSource source;
  late List<FakePoseBackend> backends;
  Object? nextOpenError;

  // 座標轉換等測試用 uniformPose（33 點疊在一起），關掉「是不是人」的過濾；
  // 過濾本身另見下方 group 與 person_presence_filter_test。
  MediaPipePoseEstimator build({
    TargetPlatform platform = TargetPlatform.android,
    PersonPresenceTuning presence = PersonPresenceTuning.off,
  }) => MediaPipePoseEstimator(
    source: source,
    platform: platform,
    presence: presence,
    createBackend: () {
      final backend = FakePoseBackend(openError: nextOpenError);
      nextOpenError = null;
      backends.add(backend);
      return backend;
    },
    now: () => DateTime.utc(2026, 12, 25),
  );

  setUp(() {
    source = FakeFrameSource();
    backends = [];
    nextOpenError = null;
  });

  test('start 載入模型並開始讀相機畫面，stop 停止讀取', () async {
    final estimator = build();
    await estimator.start();
    expect(estimator.isRunning, isTrue);
    expect(backends.single.openCalls, 1);
    expect(source.streaming, isTrue);

    await estimator.stop();
    expect(estimator.isRunning, isFalse);
    expect(source.streaming, isFalse);

    // 可再次 start，模型沿用不重新載入。
    await estimator.start();
    expect(backends, hasLength(1));
    expect(source.starts, 2);
    await estimator.dispose();
    expect(backends.single.closed, isTrue);
  });

  test('關鍵點依 BlazePose index、轉正並正規化到 0–1', () async {
    final estimator = build();
    final frames = <PoseFrame>[];
    estimator.frames.listen(frames.add);
    await estimator.start();

    // Android 後鏡頭、感光元件 90 度、直拿：要順時針轉 90 度。
    source.push(fakeCameraFrame(width: 640, height: 480));
    final backend = backends.single;
    expect(backend.detections.single.rotation, 90);

    final raw = [
      for (var i = 0; i < BlazePose.landmarkCount; i++)
        RawPoseLandmark(
          x: 0.2,
          y: 0.3,
          z: -0.1,
          visibility: i == BlazePose.leftWrist ? 1.4 : 0.8,
        ),
    ];
    backend.emit(0, [raw]);

    await pumpEventQueue();
    final frame = frames.single;
    expect(frame.landmarks, hasLength(BlazePose.landmarkCount));
    expect(
      frame.landmarks.map((l) => l.index),
      List.generate(BlazePose.landmarkCount, (i) => i),
    );
    final nose = frame.landmarks[BlazePose.nose];
    // 轉 90 度：(x, y) -> (1 - y, x)。
    expect(nose.x, closeTo(0.7, 1e-9));
    expect(nose.y, closeTo(0.2, 1e-9));
    expect(nose.z, -0.1);
    expect(nose.confidence, 0.8);
    // 可信度夾在 0–1。
    expect(frame.landmarks[BlazePose.leftWrist].confidence, 1.0);
    // 轉正後是直式（480 / 640）。
    expect(estimator.frameAspectRatio, closeTo(0.75, 1e-9));
    await estimator.dispose();
  });

  test('超出畫面的座標夾到 0–1；沒有 visibility 時用 presence', () async {
    final estimator = build(platform: TargetPlatform.iOS);
    final frames = <PoseFrame>[];
    estimator.frames.listen(frames.add);
    await estimator.start();
    source.push(
      fakeCameraFrame(width: 480, height: 640, sensorOrientation: 90),
    );
    expect(backends.single.detections.single.rotation, 0);
    backends.single.emit(0, [
      [
        const RawPoseLandmark(x: -0.2, y: 1.3, presence: 0.4),
        ...uniformPose().skip(1),
      ],
    ]);
    await pumpEventQueue();
    final first = frames.single.landmarks.first;
    expect(first.x, 0);
    expect(first.y, 1);
    expect(first.confidence, 0.4);
    await estimator.dispose();
  });

  test('Android 前鏡頭的座標跟著預覽左右鏡像', () async {
    final estimator = build();
    final frames = <PoseFrame>[];
    estimator.frames.listen(frames.add);
    await estimator.start();
    source.push(fakeCameraFrame(sensorOrientation: 270, isFrontCamera: true));
    expect(backends.single.detections.single.rotation, 270);
    backends.single.emit(0, [uniformPose(x: 0.2, y: 0.3)]);
    await pumpEventQueue();
    final nose = frames.single.landmarks.first;
    // 轉 270 度：(x, y) -> (y, 1 - x) = (0.3, 0.8)，再鏡像 x -> 0.7。
    expect(nose.x, closeTo(0.7, 1e-9));
    expect(nose.y, closeTo(0.8, 1e-9));
    await estimator.dispose();
  });

  test('沒偵測到人時發出空的 PoseFrame', () async {
    final estimator = build();
    final frames = <PoseFrame>[];
    estimator.frames.listen(frames.add);
    await estimator.start();
    source.push(fakeCameraFrame());
    backends.single.emit(0, const []);
    await pumpEventQueue();
    expect(frames.single.landmarks, isEmpty);
    await estimator.dispose();
  });

  test('時間戳嚴格遞增，被丟掉的舊畫面結果不會發出', () async {
    final estimator = build();
    final frames = <PoseFrame>[];
    estimator.frames.listen(frames.add);
    await estimator.start();
    for (var i = 0; i < 3; i++) {
      source.push(fakeCameraFrame());
    }
    final backend = backends.single;
    final stamps = backend.detections.map((d) => d.timestamp).toList();
    expect(stamps[1], greaterThan(stamps[0]));
    expect(stamps[2], greaterThan(stamps[1]));

    // 第 3 張先回來：前兩張視為已丟棄，之後再回來也忽略。
    backend.emit(2, [uniformPose()]);
    backend.emit(0, [uniformPose()]);
    await pumpEventQueue();
    expect(frames, hasLength(1));
    await estimator.dispose();
  });

  test('停止後送來的畫面與結果都忽略', () async {
    final estimator = build();
    final frames = <PoseFrame>[];
    estimator.frames.listen(frames.add);
    await estimator.start();
    source.push(fakeCameraFrame());
    await estimator.stop();
    backends.single.emit(0, [uniformPose()]);
    await pumpEventQueue();
    expect(frames, isEmpty);
    await estimator.dispose();
  });

  test('模型載入失敗時 start 丟出例外、釋放資源，之後可重試', () async {
    nextOpenError = StateError('裝置不支援');
    final estimator = build();
    await expectLater(estimator.start(), throwsStateError);
    expect(estimator.isRunning, isFalse);
    expect(backends.single.closed, isTrue);
    expect(source.starts, 0);

    await estimator.start();
    expect(estimator.isRunning, isTrue);
    expect(backends, hasLength(2));
    await estimator.dispose();
  });

  test('執行中模型出錯：frames 發出 error 並停止讀畫面', () async {
    final estimator = build();
    final errors = <Object>[];
    estimator.frames.listen((_) {}, onError: errors.add);
    await estimator.start();
    backends.single.fail(StateError('GPU 掛了'));
    await pumpEventQueue();
    expect(errors, hasLength(1));
    expect(estimator.isRunning, isFalse);
    expect(source.streaming, isFalse);
    await estimator.dispose();
  });

  test('相機串流無法開始時同樣發出 error 並停止', () async {
    final estimator = build();
    final errors = <Object>[];
    estimator.frames.listen((_) {}, onError: errors.add);
    await estimator.start();
    source.onError!(UnsupportedError('不支援 image stream'));
    await pumpEventQueue();
    expect(errors, hasLength(1));
    expect(estimator.isRunning, isFalse);
    await estimator.dispose();
  });

  test('同時呼叫兩次 start 只載入一次模型', () async {
    final gate = Completer<void>();
    final estimator = MediaPipePoseEstimator(
      source: source,
      platform: TargetPlatform.android,
      createBackend: () {
        final backend = FakePoseBackend()..openGate = gate;
        backends.add(backend);
        return backend;
      },
    );
    final first = estimator.start();
    final second = estimator.start();
    gate.complete();
    await Future.wait([first, second]);
    expect(backends, hasLength(1));
    expect(source.starts, 1);
    await estimator.dispose();
  });

  test('dispose 後不可再 start；可信度門檻限 0–1', () async {
    final estimator = build();
    expect(() => estimator.confidenceThreshold = 1.5, throwsRangeError);
    estimator.confidenceThreshold = 0.7;
    expect(estimator.confidenceThreshold, 0.7);
    await estimator.dispose();
    await expectLater(estimator.start(), throwsStateError);
  });

  test('橫拿手機時 Android 後鏡頭不需旋轉', () async {
    final estimator = build();
    await estimator.start();
    source.push(
      fakeCameraFrame(deviceOrientation: DeviceOrientation.landscapeLeft),
    );
    expect(backends.single.detections.single.rotation, 0);
    expect(estimator.frameAspectRatio, closeTo(640 / 480, 1e-9));
    await estimator.dispose();
  });

  group('畫面沒有人時不當成有人（#114）', () {
    late MediaPipePoseEstimator estimator;
    late List<PoseFrame> frames;

    setUp(() async {
      // iOS 後鏡頭直拿、正方形畫面：模型座標與預覽座標相同，方便對照。
      estimator = build(
        platform: TargetPlatform.iOS,
        presence: const PersonPresenceTuning(),
      );
      frames = [];
      estimator.frames.listen(frames.add);
      await estimator.start();
    });

    tearDown(() => estimator.dispose());

    /// 送一張畫面並讓模型對它回傳 [pose]。
    Future<void> detect(List<RawPoseLandmark>? pose) async {
      source.push(fakeCameraFrame(width: 640, height: 640));
      final backend = backends.single;
      backend.emit(backend.detections.length - 1, [?pose]);
      await pumpEventQueue();
    }

    test('預設使用具名常數的門檻', () {
      expect(
        MediaPipePoseEstimator.defaultPresence,
        const PersonPresenceTuning(),
      );
      expect(
        MediaPipePoseEstimator.defaultPresence.requiredConsecutiveFrames,
        kPersonRequiredConsecutiveFrames,
      );
    });

    test('實機 #114 的誤判骨架：每個畫面都發出空的 PoseFrame', () async {
      for (var i = 0; i < 10; i++) {
        await detect(paperFalsePositiveRaw());
      }
      // 畫面照常發出（處理速度量測不受影響），只是沒有關鍵點。
      expect(frames, hasLength(10));
      expect(frames.every((f) => f.landmarks.isEmpty), isTrue);
    });

    test('正常的人連續數個畫面通過後才發出關鍵點', () async {
      for (var i = 0; i < kPersonRequiredConsecutiveFrames + 2; i++) {
        await detect(standingPersonRaw());
      }
      expect(frames.map((f) => f.landmarks.length), [
        for (var i = 1; i < kPersonRequiredConsecutiveFrames; i++) 0,
        BlazePose.landmarkCount,
        BlazePose.landmarkCount,
        BlazePose.landmarkCount,
      ]);
    });

    test('核心點信心不足或外框太小的畫面清掉骨架並重新累積', () async {
      for (var i = 0; i < kPersonRequiredConsecutiveFrames; i++) {
        await detect(standingPersonRaw());
      }
      expect(frames.last.landmarks, isNotEmpty);

      await detect(standingPersonRaw(coreVisibility: 0.4));
      expect(frames.last.landmarks, isEmpty);
      await detect(standingPersonRaw());
      expect(frames.last.landmarks, isEmpty, reason: '要重新累積');

      for (var i = 1; i < kPersonRequiredConsecutiveFrames; i++) {
        await detect(standingPersonRaw());
      }
      expect(frames.last.landmarks, isNotEmpty);

      await detect(standingPersonRaw(scale: 0.2, center: (x: 0.85, y: 0.15)));
      expect(frames.last.landmarks, isEmpty);
    });

    test('沒偵測到人的畫面中斷累積', () async {
      await detect(standingPersonRaw());
      await detect(null);
      for (var i = 1; i < kPersonRequiredConsecutiveFrames; i++) {
        await detect(standingPersonRaw());
      }
      expect(frames.last.landmarks, isEmpty);
      await detect(standingPersonRaw());
      expect(frames.last.landmarks, isNotEmpty);
    });

    test('stop 後重新 start 要重新累積', () async {
      for (var i = 0; i < kPersonRequiredConsecutiveFrames; i++) {
        await detect(standingPersonRaw());
      }
      expect(frames.last.landmarks, isNotEmpty);
      await estimator.stop();
      await estimator.start();
      await detect(standingPersonRaw());
      expect(frames.last.landmarks, isEmpty);
    });
  });
}
