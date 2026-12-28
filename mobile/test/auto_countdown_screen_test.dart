import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/app/theme/posego_palette.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/core/membership/membership_gate.dart';
import 'package:posego/core/pose/coach/pose_matcher.dart';
import 'package:posego/core/pose/live_coach_settings.dart';
import 'package:posego/core/pose/mediapipe_pose_estimator.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/core/pose/pose_landmarker_backend.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/capture/coach_prompt_panel.dart';
import 'package:posego/features/capture/live_pose_overlay.dart';
import 'package:posego/shared/widgets/sticker_card.dart';

import 'helpers/capture_settings.dart';
import 'helpers/coach_fakes.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';
import 'helpers/pose_fakes.dart';

final _t0 = DateTime.utc(2026, 12, 25, 12);

BodyPoints _wallArms({
  double leftShoulder = 148,
  double scale = 0.3,
  math.Point<double> origin = const math.Point(0.5, 0.3),
}) => poseFromAngles(
  scale: scale,
  origin: origin,
  leftShoulder: leftShoulder,
  rightShoulder: 148,
  leftElbow: 172,
  rightElbow: 172,
  leftHip: 176,
  rightHip: 176,
  leftKnee: 174,
  rightKnee: 174,
);

void main() {
  late GoRouter router;
  late ControllablePoseEstimator estimator;
  late DateTime clock;

  setUp(() {
    estimator = ControllablePoseEstimator();
    clock = _t0;
  });
  tearDown(() => router.dispose());

  Future<void> pumpSession(
    WidgetTester tester, {
    String pose = 'wall-arms-up',
    bool liveCoachEnabled = true,
    PoseEstimator? poseEstimator,
  }) async {
    router = createAppRouter(initialLocation: Routes.captureSessionFor(pose));
    useZhTwPhone(tester);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _ReviewedReferenceBundle(rootBundle),
        child: PoseGoApp(
          services: AppServices(
            camera: RecordingCameraService(photoPath: '/tmp/p.jpg'),
            poseEstimator: poseEstimator ?? estimator,
            cameraPermission: FakeCameraPermissionGateway(
              currentStatus: CameraPermissionStatus.granted,
            ),
            liveCoach: LiveCoachSettings(enabled: liveCoachEnabled),
            // 自動倒數是會員功能（#96）；閘門測試另見 membership_gate_points_test。
            membership: MembershipGate.member(),
          ),
          router: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 連續送 12 個畫面（約 0.4 秒）。
  Future<void> hold(WidgetTester tester, BodyPoints points) async {
    for (var i = 0; i < 12; i++) {
      estimator.emit(frameOf(points, timestamp: clock));
      clock = clock.add(const Duration(milliseconds: 33));
    }
    await tester.pump();
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    // 讓離開時還在跑的倒數計時器走完。
    await tester.pump(const Duration(seconds: 12));
  }

  // #85：倒數、連拍與自動倒數在齒輪打開的設定面板裡。用固定時間 pump 而不是
  // pumpAndSettle，倒數中開面板才不會把倒數整個跑完。
  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(CaptureControlKeys.settings));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> closeSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(CaptureControlKeys.settingsDone));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> pickInSettings(WidgetTester tester, String label) async {
    await openSettings(tester);
    await tester.tap(
      find.descendant(
        of: find.byKey(CaptureControlKeys.settingsSheet),
        matching: find.text(label),
      ),
    );
    await tester.pump();
    await closeSettings(tester);
  }

  Future<void> enableAuto(WidgetTester tester) async {
    await openSettings(tester);
    await tester.tap(find.byKey(CaptureSessionKeys.autoCountdown));
    await tester.pump();
    await closeSettings(tester);
  }

  Finder bigCountdown() => find.byKey(CaptureControlKeys.countdownBig);

  /// 讀開關狀態：開面板看一眼再關上。
  Future<Switch> toggle(WidgetTester tester) async {
    await openSettings(tester);
    final widget = tester.widget<Switch>(
      find.byKey(CaptureSessionKeys.autoCountdown),
    );
    await closeSettings(tester);
    return widget;
  }

  testWidgets('預設關閉：姿勢到位再久也不會自動倒數', (tester) async {
    await pumpSession(tester);
    expect((await toggle(tester)).value, isFalse);
    await hold(tester, _wallArms());
    expect(find.byKey(CaptureSessionKeys.coachAchieved), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(bigCountdown(), findsNothing);
    await leave(tester);
  });

  testWidgets('開啟後姿勢到位並穩定 2 秒：自動開始倒數，倒數完拍照進檢視頁', (tester) async {
    await pumpSession(tester);
    await enableAuto(tester);
    expect((await toggle(tester)).value, isTrue);

    await hold(tester, _wallArms());
    await tester.pump(const Duration(milliseconds: 1500));
    expect(bigCountdown(), findsNothing);

    await tester.pump(const Duration(milliseconds: 600));
    expect(bigCountdown(), findsOneWidget);

    // 倒數 5 → 0（預設 5 秒），仍維持姿勢。
    for (var i = 0; i < 6; i++) {
      await hold(tester, _wallArms());
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
    await leave(tester);
  });

  testWidgets('穩定途中偏離：計時重來，不會在原本的時間點開始', (tester) async {
    await pumpSession(tester);
    await enableAuto(tester);
    await hold(tester, _wallArms());
    await tester.pump(const Duration(milliseconds: 1200));
    await hold(tester, _wallArms(leftShoulder: 90));
    expect(
      find.byKey(CaptureSessionKeys.coachAdjust),
      findsOneWidget,
      reason:
          'DBG ${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).toList()} keys=${find.byType(StickerCard).evaluate().map((e) => e.widget.key).toList()}',
    );
    await hold(tester, _wallArms());
    await tester.pump(const Duration(milliseconds: 1200));
    expect(bigCountdown(), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(bigCountdown(), findsOneWidget);
    await leave(tester);
  });

  testWidgets('倒數中偏離姿勢：取消倒數，提示區以黃色說明原因', (tester) async {
    await pumpSession(tester);
    await enableAuto(tester);
    await hold(tester, _wallArms());
    await tester.pump(const Duration(seconds: 2));
    expect(bigCountdown(), findsOneWidget);

    await hold(tester, _wallArms(leftShoulder: 90));
    await tester.pump(const Duration(milliseconds: 500));
    expect(bigCountdown(), findsNothing);

    final notice = find.byKey(CoachPromptKeys.autoCancelled);
    expect(notice, findsOneWidget);
    expect(find.textContaining('姿勢跑掉了，倒數已取消'), findsOneWidget);
    expect(
      tester.widget<StickerCard>(notice).fill,
      PoseGoPalette.sticker.currentStep,
    );
    // 沒有拍照。
    expect(find.byKey(ScreenKeys.captureReview), findsNothing);

    // 原因停留一陣子後消失，回到一般提示。期間持續送影格，即時教練才不會因為沒畫面而暫停。
    for (var i = 0; i < 5; i++) {
      await hold(tester, _wallArms(leftShoulder: 90));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(notice, findsNothing);
    expect(find.byKey(CaptureSessionKeys.coachAdjust), findsOneWidget);
    await leave(tester);
  });

  testWidgets('取消後回到姿勢並穩定：重新開始倒數', (tester) async {
    await pumpSession(tester);
    await enableAuto(tester);
    await hold(tester, _wallArms());
    await tester.pump(const Duration(seconds: 2));
    await hold(tester, _wallArms(leftShoulder: 90));
    await tester.pump(const Duration(milliseconds: 500));
    expect(bigCountdown(), findsNothing);

    await hold(tester, _wallArms());
    await tester.pump(const Duration(seconds: 2));
    expect(bigCountdown(), findsOneWidget);
    await leave(tester);
  });

  testWidgets('倒數中關閉開關：取消倒數，改回手動', (tester) async {
    await pumpSession(tester);
    await enableAuto(tester);
    await hold(tester, _wallArms());
    await tester.pump(const Duration(seconds: 2));
    expect(bigCountdown(), findsOneWidget);

    // 倒數大圖不蓋住控制列，開關仍可點。
    await enableAuto(tester);
    await tester.pump();
    expect((await toggle(tester)).value, isFalse);
    expect(bigCountdown(), findsNothing);
    expect(find.byKey(CoachPromptKeys.autoCancelled), findsNothing);

    await tester.pump(const Duration(seconds: 10));
    expect(find.byKey(ScreenKeys.captureReview), findsNothing);
    await leave(tester);
  });

  testWidgets('手動快門不受影響：開著自動倒數也能立刻拍', (tester) async {
    await pumpSession(tester);
    await enableAuto(tester);
    await pickInSettings(tester, '關');
    await tester.tap(find.byKey(CaptureSessionKeys.shutter));
    await declinePhotoLocation(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
    await leave(tester);
  });

  testWidgets('手動倒數不受自動倒數影響：偏離姿勢不會取消手動倒數', (tester) async {
    await pumpSession(tester);
    await enableAuto(tester);
    await tester.tap(find.byKey(CaptureControlKeys.shutter));
    await declinePhotoLocation(tester);
    await tester.pump();
    expect(bigCountdown(), findsOneWidget);
    await hold(tester, _wallArms(leftShoulder: 90));
    await tester.pump(const Duration(seconds: 1));
    expect(bigCountdown(), findsOneWidget);
    await leave(tester);
  });

  testWidgets('AI 失效：開關自動停用並說明原因，倒數中失效會取消', (tester) async {
    await pumpSession(tester);
    await enableAuto(tester);
    await hold(tester, _wallArms());
    await tester.pump(const Duration(seconds: 2));
    expect(bigCountdown(), findsOneWidget);

    estimator.fail(StateError('GPU delegate 掛了'));
    await tester.pump();
    await tester.pump();
    expect(bigCountdown(), findsNothing);
    expect((await toggle(tester)).onChanged, isNull);
    expect((await toggle(tester)).value, isFalse);
    await openSettings(tester);
    expect(find.byKey(CaptureControlKeys.autoCountdownReason), findsOneWidget);
    expect(find.textContaining('即時教練暫停中，無法自動倒數'), findsOneWidget);
    await closeSettings(tester);
    expect(find.byKey(CoachPromptKeys.autoCancelled), findsOneWidget);
    expect(find.textContaining('即時教練暫停了，倒數已取消'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await leave(tester);
  });

  testWidgets('姿勢未經審核（沒有提示）：開關停用並說明原因', (tester) async {
    await pumpSession(tester, pose: 'garden-bench-relax');
    await hold(tester, _wallArms());
    expect((await toggle(tester)).onChanged, isNull);
    await openSettings(tester);
    expect(find.textContaining('還沒有可比對的標準'), findsOneWidget);
    await tester.tap(find.byKey(CaptureSessionKeys.autoCountdown));
    await closeSettings(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(bigCountdown(), findsNothing);
    await leave(tester);
  });

  testWidgets('畫面沒有人時 MediaPipe 誤判出骨架：不畫骨架、不出提示、不自動倒數（#114）', (tester) async {
    // 走正式的 MediaPipePoseEstimator（含「是不是人」的過濾），只換掉相機與模型。
    // iOS 後鏡頭直拿、正方形畫面：模型座標就是預覽座標。
    final source = FakeFrameSource();
    final backend = FakePoseBackend();
    final real = MediaPipePoseEstimator(
      source: source,
      platform: TargetPlatform.iOS,
      createBackend: () => backend,
      now: () => clock,
    );
    await pumpSession(tester, poseEstimator: real);
    await enableAuto(tester);
    expect(source.streaming, isTrue);

    /// 約 0.4 秒內送 12 張畫面，模型每張都回傳 [raw]。
    Future<void> holdRaw(List<RawPoseLandmark> raw) async {
      for (var i = 0; i < 12; i++) {
        source.push(fakeCameraFrame(width: 640, height: 640));
        backend.emit(backend.detections.length - 1, [raw]);
        clock = clock.add(const Duration(milliseconds: 33));
      }
      await tester.pump();
    }

    // 誤判的骨架剛好是「雙手上舉」的形狀（角度比對不看大小），沒過濾就會判定到位。
    final paper = rawPoseFromPoints(
      _wallArms(scale: 0.06, origin: const math.Point(0.85, 0.08)),
      visibility: 0.6,
      coreVisibility: 0.52,
    );
    for (var s = 0; s < 3; s++) {
      await holdRaw(paper);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(LivePoseOverlayKeys.skeleton), findsNothing);
      expect(find.byKey(CaptureSessionKeys.coachAchieved), findsNothing);
      expect(find.byKey(CaptureSessionKeys.coachAdjust), findsNothing);
      expect(bigCountdown(), findsNothing);
    }

    // 對照：真人站在鏡頭前做同一個姿勢，骨架、到位提示與自動倒數都正常。
    final person = rawPoseFromPoints(
      _wallArms(scale: 0.25, origin: const math.Point(0.5, 0.28)),
    );
    await holdRaw(person);
    // estimator 的 frames 不是同步 stream，多 pump 一次讓骨架與提示重建。
    await tester.pump();
    expect(find.byKey(LivePoseOverlayKeys.skeleton), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.coachAchieved), findsOneWidget);
    for (var s = 0; s < 3; s++) {
      await tester.pump(const Duration(milliseconds: 700));
      await holdRaw(person);
    }
    expect(bigCountdown(), findsOneWidget);
    await leave(tester);
    unawaited(real.dispose());
    await tester.pump();
  });

  testWidgets('即時教練被關閉：開關停用並說明原因', (tester) async {
    await pumpSession(tester, liveCoachEnabled: false);
    await tester.pump();
    expect((await toggle(tester)).onChanged, isNull);
    await openSettings(tester);
    expect(find.textContaining('即時教練已關閉，無法自動倒數'), findsOneWidget);
    await closeSettings(tester);
    await leave(tester);
  });
}

/// 參考姿勢檔目前都是未審核；這個 bundle 在測試中把
/// `assets/poses/references/*.json` 視為已審核（範例檔 garden-bench-relax 維持未審核）。
class _ReviewedReferenceBundle extends CachingAssetBundle {
  _ReviewedReferenceBundle(this._inner);

  final AssetBundle _inner;

  @override
  Future<ByteData> load(String key) async {
    final data = await _inner.load(key);
    if (!key.startsWith('assets/poses/references/') ||
        key.contains('garden-bench-relax')) {
      return data;
    }
    final json =
        (jsonDecode(utf8.decode(data.buffer.asUint8List())) as Map)
            .cast<String, Object?>()
          ..['reviewed'] = true
          ..['reviewedBy'] = 'test'
          ..['reviewedAt'] = '2026-12-25';
    return ByteData.sublistView(utf8.encode(jsonEncode(json)));
  }
}
