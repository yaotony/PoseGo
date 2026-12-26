import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_lens.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/features/capture/camera_permission_screen.dart';
import 'package:posego/features/capture/capture_session_screen.dart';

import 'helpers/capture_settings.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late FakeCameraPermissionGateway gateway;
  late RecordingCameraService camera;

  setUp(() {
    gateway = FakeCameraPermissionGateway(
      currentStatus: CameraPermissionStatus.granted,
    );
    camera = RecordingCameraService();
  });

  tearDown(() => router.dispose());

  Future<void> pumpAt(WidgetTester tester, String location) async {
    useZhTwPhone(tester);
    router = createAppRouter(initialLocation: location);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(gateway: gateway, camera: camera),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  void lifecycle(WidgetTester tester, List<AppLifecycleState> states) {
    for (final state in states) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  group('權限分流', () {
    testWidgets('未詢問：換成權限說明頁，不開相機也不跳系統對話框', (tester) async {
      gateway.currentStatus = CameraPermissionStatus.unknown;
      await pumpAt(tester, Routes.captureSession);

      expect(find.byKey(ScreenKeys.cameraPermission), findsOneWidget);
      expect(find.byKey(PermissionKeys.allow), findsOneWidget);
      expect(gateway.requestCalls, 0);
      expect(camera.initializeCalls, 0);
    });

    testWidgets('拒絕：同樣先說明，按下允許後才請求，允許後回到同一個姿勢', (tester) async {
      gateway.currentStatus = CameraPermissionStatus.denied;
      await pumpAt(tester, Routes.captureSessionFor('street-walk-turn'));
      expect(find.byKey(PermissionKeys.allow), findsOneWidget);

      await tester.tap(find.byKey(PermissionKeys.allow));
      await tester.pumpAndSettle();
      expect(gateway.requestCalls, 1);
      await tester.tap(find.byKey(PermissionKeys.startCapture));
      await tester.pumpAndSettle();

      expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
      expect(find.text('街頭回頭走 · 腳架模式'), findsOneWidget);
      expect(camera.isInitialized, isTrue);
    });

    for (final status in [
      CameraPermissionStatus.permanentlyDenied,
      CameraPermissionStatus.restricted,
    ]) {
      testWidgets('${status.name}：直接顯示只能前往設定的畫面', (tester) async {
        gateway.currentStatus = status;
        await pumpAt(tester, Routes.captureSession);

        expect(find.byKey(PermissionKeys.denied), findsOneWidget);
        expect(find.text('相機權限已關閉'), findsOneWidget);
        expect(find.byKey(PermissionKeys.retry), findsNothing);
        expect(find.byKey(PermissionKeys.allow), findsNothing);
        expect(gateway.requestCalls, 0);

        await tester.tap(find.byKey(PermissionKeys.openSettings));
        await tester.pumpAndSettle();
        expect(gateway.openSettingsCalls, 1);
        expect(camera.initializeCalls, 0);
      });
    }

    testWidgets('允許：直接開啟相機預覽', (tester) async {
      await pumpAt(tester, Routes.captureSession);
      expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
      expect(camera.initializeCalls, 1);
      expect(camera.isInitialized, isTrue);
    });
  });

  group('生命週期', () {
    testWidgets('進背景釋放相機，回前景重新開啟', (tester) async {
      await pumpAt(tester, Routes.captureSession);
      expect(camera.isInitialized, isTrue);

      lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      await tester.pumpAndSettle();
      expect(camera.isInitialized, isFalse);
      expect(camera.disposeCalls, 1, reason: '連續的背景事件只釋放一次');

      lifecycle(tester, [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pumpAndSettle();
      expect(camera.isInitialized, isTrue);
      expect(camera.initializeCalls, 2);
      expect(find.byKey(CaptureSessionKeys.cameraError), findsNothing);
    });

    testWidgets('在背景時權限被關掉，回前景改到權限說明頁', (tester) async {
      await pumpAt(tester, Routes.captureSession);
      lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.paused]);
      await tester.pumpAndSettle();

      gateway.currentStatus = CameraPermissionStatus.permanentlyDenied;
      lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pumpAndSettle();

      expect(find.byKey(PermissionKeys.denied), findsOneWidget);
      expect(camera.initializeCalls, 1);
    });

    testWidgets('離開拍攝畫面時釋放相機', (tester) async {
      await pumpAt(tester, Routes.captureSession);
      await tester.tap(find.byKey(CaptureSessionKeys.close));
      await tester.pumpAndSettle();

      expect(find.byKey(ScreenKeys.home), findsOneWidget);
      expect(camera.isInitialized, isFalse);
      expect(camera.disposeCalls, greaterThanOrEqualTo(1));
    });

    testWidgets('相機打不開時顯示說明，可重新開啟', (tester) async {
      camera.failInitialize = true;
      await pumpAt(tester, Routes.captureSession);
      expect(find.byKey(CaptureSessionKeys.cameraError), findsOneWidget);
      expect(find.text('相機打不開，可能正被其他 App 使用。'), findsOneWidget);

      camera.failInitialize = false;
      await tester.tap(find.byKey(CaptureSessionKeys.cameraRetry));
      await tester.pumpAndSettle();
      expect(find.byKey(CaptureSessionKeys.cameraError), findsNothing);
      expect(camera.isInitialized, isTrue);
    });
  });

  group('快門與鏡頭', () {
    testWidgets('相機打不開時快門仍可按，給出提示', (tester) async {
      camera.failInitialize = true;
      await pumpAt(tester, Routes.captureSession);

      await timerOff(tester);
      await tester.tap(find.byKey(CaptureSessionKeys.shutter));
      await tester.pump();
      expect(find.text('相機還沒準備好，請稍候再按一次。'), findsOneWidget);
    });

    testWidgets('拍到照片後進入檢視頁，說明照片只存在手機上', (tester) async {
      camera = RecordingCameraService(photoPath: '/tmp/photo.jpg');
      await pumpAt(tester, Routes.captureSession);

      await timerOff(tester);
      await tester.tap(find.byKey(CaptureSessionKeys.shutter));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
      expect(find.text('照片只存在這支手機的 App 私有目錄，不會自動上傳。'), findsOneWidget);
    });

    testWidgets('翻轉鏡頭切換前後鏡頭', (tester) async {
      await pumpAt(tester, Routes.captureSession);
      await tester.tap(find.byKey(CaptureSessionKeys.flip));
      await tester.pumpAndSettle();
      expect(camera.switchCalls, 1);
      expect(camera.lens, CameraLens.front);
    });

    testWidgets('只有一顆鏡頭時提示無法切換', (tester) async {
      camera = RecordingCameraService(bothLenses: false);
      await pumpAt(tester, Routes.captureSession);
      await tester.tap(find.byKey(CaptureSessionKeys.flip));
      await tester.pump();
      expect(camera.switchCalls, 0);
      expect(find.text('這台裝置只有一顆鏡頭，無法切換。'), findsOneWidget);
    });
  });
}
