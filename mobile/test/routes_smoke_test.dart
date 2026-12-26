import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/features/capture/camera_permission_screen.dart';
import 'package:posego/features/capture/capture_onboarding_screen.dart';
import 'package:posego/features/shell/app_shell.dart';

import 'helpers/fakes.dart';

void main() {
  late GoRouter router;
  late FakeCameraPermissionGateway gateway;

  setUp(() {
    router = createAppRouter();
    gateway = FakeCameraPermissionGateway();
  });

  tearDown(() => router.dispose());

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(gateway: gateway),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('全部路由都能開啟對應畫面', (tester) async {
    // 拍攝畫面需要相機權限，未允許會換成權限說明頁（另有測試涵蓋）。
    gateway.currentStatus = CameraPermissionStatus.granted;
    await pumpApp(tester);
    expect(find.byKey(ScreenKeys.home), findsOneWidget);

    final cases = <String, Key>{
      Routes.gallery: ScreenKeys.gallery,
      Routes.poseDetail('beach-001'): ScreenKeys.poseDetail,
      Routes.captureOnboarding: ScreenKeys.captureOnboarding,
      Routes.capturePermission: ScreenKeys.cameraPermission,
      Routes.captureSession: ScreenKeys.captureSession,
      Routes.favorites: ScreenKeys.favorites,
      Routes.me: ScreenKeys.me,
      Routes.home: ScreenKeys.home,
    };

    for (final entry in cases.entries) {
      router.go(entry.key);
      await tester.pumpAndSettle();
      expect(
        find.byKey(entry.value),
        findsOneWidget,
        reason: '路由 ${entry.key} 應顯示 ${entry.value}',
      );
    }

    // 只是逐一開啟畫面，不應觸發任何權限請求。
    expect(gateway.requestCalls, 0);
  });

  testWidgets('從圖鑑 push 到訂閱頁，pop 後回到圖鑑', (tester) async {
    await pumpApp(tester);
    router.go(Routes.gallery);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.gallery), findsOneWidget);

    unawaited(router.push(Routes.membership));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.membership), findsOneWidget);
    // 全螢幕畫面：不顯示分頁列，也不會把「我的」分頁帶進堆疊。
    expect(find.byType(NavigationBar), findsNothing);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.membership), findsNothing);
    expect(find.byKey(ScreenKeys.gallery), findsOneWidget);
  });

  testWidgets('姿勢詳情顯示路由帶入的姿勢編號', (tester) async {
    await pumpApp(tester);
    router.push(Routes.poseDetail('city-007'));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    expect(find.textContaining('city-007'), findsOneWidget);
  });

  testWidgets('底部分頁列切換四個分頁，中央拍攝直接進拍攝流程（未允許相機時先到權限說明）', (tester) async {
    await pumpApp(tester);

    final tabs = <Key, Key>{
      NavKeys.gallery: ScreenKeys.gallery,
      NavKeys.favorites: ScreenKeys.favorites,
      NavKeys.me: ScreenKeys.me,
      NavKeys.home: ScreenKeys.home,
    };
    for (final entry in tabs.entries) {
      await tester.tap(find.byKey(entry.key));
      await tester.pumpAndSettle();
      expect(find.byKey(entry.value), findsOneWidget);
    }

    await tester.tap(find.byKey(NavKeys.capture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureOnboarding), findsNothing);
    expect(find.byKey(ScreenKeys.cameraPermission), findsOneWidget);
    // 拍攝流程是全螢幕，不顯示分頁列。
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('onboarding 三步走完後前往相機權限說明', (tester) async {
    await pumpApp(tester);
    router.push(Routes.captureOnboarding);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(OnboardingKeys.next));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OnboardingKeys.next));
    await tester.pumpAndSettle();
    expect(find.byKey(OnboardingKeys.next), findsNothing);

    await tester.tap(find.byKey(OnboardingKeys.finish));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.cameraPermission), findsOneWidget);
    expect(gateway.requestCalls, 0);
  });

  Future<void> finishOnboarding(WidgetTester tester) async {
    await tester.tap(find.byKey(OnboardingKeys.next));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OnboardingKeys.next));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OnboardingKeys.finish));
    await tester.pumpAndSettle();
  }

  testWidgets('權限允許後可從權限畫面進入腳架拍攝畫面', (tester) async {
    await pumpApp(tester);
    router.push(Routes.captureOnboarding);
    await tester.pumpAndSettle();
    await finishOnboarding(tester);

    await tester.tap(find.byKey(PermissionKeys.allow));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(PermissionKeys.startCapture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
  });

  testWidgets('已允許相機時，onboarding 最後一步直接進入腳架拍攝畫面', (tester) async {
    gateway.currentStatus = CameraPermissionStatus.granted;
    await pumpApp(tester);
    router.push(Routes.captureOnboarding);
    await tester.pumpAndSettle();
    await finishOnboarding(tester);

    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(gateway.requestCalls, 0);
  });

  testWidgets('中央相機鈕不經教學：未允許相機先到權限說明，允許後直接進拍攝畫面（#79）', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(NavKeys.capture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.cameraPermission), findsOneWidget);

    // 使用者到系統設定開啟權限後，中央相機鈕直接進入拍攝畫面。
    gateway.currentStatus = CameraPermissionStatus.granted;
    router.go(Routes.home);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NavKeys.capture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
