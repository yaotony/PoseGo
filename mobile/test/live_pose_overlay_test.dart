import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/core/pose/live_coach_settings.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/capture/live_pose_overlay.dart';

import 'helpers/capture_settings.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';
import 'helpers/pose_fakes.dart';

void main() {
  late GoRouter router;

  setUp(() => router = createAppRouter(initialLocation: Routes.captureSession));
  tearDown(() => router.dispose());

  Future<RecordingCameraService> pumpSession(
    WidgetTester tester, {
    required PoseEstimator estimator,
    bool liveCoachEnabled = true,
  }) async {
    useZhTwPhone(tester);
    // 關鍵點是真的檔案 I/O，先用 runAsync 載好（#113）。
    await tester.runAsync(() => CaptureSessionScreen.landmarksStore.load());
    final camera = RecordingCameraService(photoPath: '/tmp/p.jpg');
    await tester.pumpWidget(
      PoseGoApp(
        services: AppServices(
          camera: camera,
          poseEstimator: estimator,
          cameraPermission: FakeCameraPermissionGateway(
            currentStatus: CameraPermissionStatus.granted,
          ),
          liveCoach: LiveCoachSettings(enabled: liveCoachEnabled),
        ),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
    return camera;
  }

  Future<void> expectShutterWorks(WidgetTester tester) async {
    await timerOff(tester);
    await tester.tap(find.byKey(CaptureSessionKeys.shutter));
    await declinePhotoLocation(tester);
    await tester.pumpAndSettle();
    // 拍到照片後進入檢視連拍頁（#30）。
    expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  testWidgets('偵測到人時在預覽上畫出即時骨架', (tester) async {
    final estimator = StubPoseEstimator(scriptedFrames: [standingPoseFrame()]);
    await pumpSession(tester, estimator: estimator);
    expect(estimator.isRunning, isTrue);
    expect(find.byKey(LivePoseOverlayKeys.skeleton), findsOneWidget);
    expect(find.byKey(LivePoseOverlayKeys.pausedHint), findsNothing);
    // 原本的姿勢導引仍在。
    expect(find.byKey(CaptureSessionKeys.skeleton), findsOneWidget);

    await leave(tester);
    expect(estimator.isRunning, isFalse);
  });

  testWidgets('AI 初始化失敗：顯示「即時教練暫停」，預覽與快門照常', (tester) async {
    await pumpSession(tester, estimator: FailingPoseEstimator());
    expect(find.byKey(LivePoseOverlayKeys.pausedHint), findsOneWidget);
    expect(find.text('即時教練暫停'), findsOneWidget);
    expect(find.text('這台手機目前無法辨識姿勢，仍可照常拍照。'), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.cameraError), findsNothing);
    await expectShutterWorks(tester);
    await leave(tester);
  });

  testWidgets('辨識中出錯：骨架消失並顯示暫停提示', (tester) async {
    final estimator = ControllablePoseEstimator();
    await pumpSession(tester, estimator: estimator);
    estimator.emit(standingPoseFrame());
    await tester.pump();
    expect(find.byKey(LivePoseOverlayKeys.skeleton), findsOneWidget);

    estimator.fail(StateError('模型錯誤'));
    await tester.pump();
    expect(find.byKey(LivePoseOverlayKeys.skeleton), findsNothing);
    expect(find.byKey(LivePoseOverlayKeys.pausedHint), findsOneWidget);
    await expectShutterWorks(tester);
    await leave(tester);
  });

  testWidgets('處理速度低於門檻：降級為暫停並說明原因', (tester) async {
    final estimator = ControllablePoseEstimator();
    await pumpSession(tester, estimator: estimator);
    // 每秒只有 2 個結果，暖機 3 秒＋量測 5 秒後判定太慢。
    for (var s = 0; s < 9; s++) {
      estimator
        ..emit(standingPoseFrame())
        ..emit(standingPoseFrame());
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.byKey(LivePoseOverlayKeys.pausedHint), findsOneWidget);
    expect(find.text('這台手機辨識速度不夠，先暫停；仍可照常拍照。'), findsOneWidget);
    expect(estimator.isRunning, isFalse);
    await expectShutterWorks(tester);
    await leave(tester);
  });

  testWidgets('使用者關閉即時教練：不啟動辨識並顯示已關閉', (tester) async {
    final estimator = ControllablePoseEstimator();
    await pumpSession(tester, estimator: estimator, liveCoachEnabled: false);
    expect(estimator.startCalls, 0);
    expect(find.byKey(LivePoseOverlayKeys.offHint), findsOneWidget);
    expect(find.text('即時教練已關閉'), findsOneWidget);
    await leave(tester);
  });

  group('LivePoseSkeletonPainter.project', () {
    const canvas = Size(390, 844);

    test('沒有畫面比例時直接按畫布比例縮放', () {
      expect(
        LivePoseSkeletonPainter.project(0.5, 0.25, canvas, null),
        const Offset(195, 211),
      );
    });

    test('畫面比畫布寬時以高度填滿、左右裁切（cover）', () {
      // 3:4 畫面放進 390×844：高度 844，寬 633，左右各裁 121.5。
      final p = LivePoseSkeletonPainter.project(0, 0.5, canvas, 0.75);
      expect(p.dx, closeTo(-121.5, 1e-9));
      expect(p.dy, closeTo(422, 1e-9));
      final center = LivePoseSkeletonPainter.project(0.5, 0.5, canvas, 0.75);
      expect(center, const Offset(195, 422));
    });

    test('畫面比畫布窄時以寬度填滿、上下裁切', () {
      // 0.25 寬高比：寬 390、高 1560，上下各裁 358。
      final p = LivePoseSkeletonPainter.project(1, 0, canvas, 0.25);
      expect(p.dx, closeTo(390, 1e-9));
      expect(p.dy, closeTo(-358, 1e-9));
    });
  });
}
