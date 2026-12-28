import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/capture_session_screen.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;

  setUp(() => router = createAppRouter(initialLocation: Routes.captureSession));
  tearDown(() => router.dispose());

  Future<void> pumpSession(WidgetTester tester) async {
    useZhTwPhone(tester);
    // 關鍵點是真的檔案 I/O，先用 runAsync 載好（#113）。
    await tester.runAsync(() => CaptureSessionScreen.landmarksStore.load());
    final gateway = FakeCameraPermissionGateway(
      currentStatus: CameraPermissionStatus.granted,
    );
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(gateway: gateway),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  SegmentedButton<int> timer(WidgetTester tester) =>
      tester.widget(find.byKey(CaptureSessionKeys.timer));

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

  Finder inSheet(String label) => find.descendant(
    of: find.byKey(CaptureControlKeys.settingsSheet),
    matching: find.text(label),
  );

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

  Finder countdownText(String value) => find.descendant(
    of: find.byKey(CaptureSessionKeys.countdown),
    matching: find.text(value),
  );

  testWidgets('拍攝畫面顯示預覽導引、倒數、提示區與控制列', (tester) async {
    await pumpSession(tester);

    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.skeleton), findsOneWidget);
    expect(find.text('海邊回眸 · 腳架模式'), findsOneWidget);
    expect(countdownText('5'), findsOneWidget);
    // 還沒偵測到人：提示區不顯示任何提示（即時提示見 coach_prompt_test.dart）。
    expect(find.byKey(CaptureSessionKeys.coachAdjust), findsNothing);
    expect(find.byKey(CaptureSessionKeys.coachAchieved), findsNothing);

    expect(find.byKey(CaptureSessionKeys.close), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.flip), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.shutter), findsOneWidget);
    expect(find.text('拍'), findsOneWidget);
    // 底部只有構圖列與一列控制（#85）：倒數、連拍、自動倒數在設定面板。
    expect(find.byKey(CaptureControlKeys.settings), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.autoCountdown), findsNothing);
    await openSettings(tester);
    for (final label in ['關', '3 秒', '5 秒', '10 秒', '1 張', '3 張', '5 張']) {
      expect(inSheet(label), findsOneWidget);
    }
    expect(find.byKey(CaptureSessionKeys.autoCountdown), findsOneWidget);
    expect(find.text('穩定後自動倒數'), findsOneWidget);
    await closeSettings(tester);
  });

  testWidgets('計時器分段切換會改變選取狀態與倒數顯示', (tester) async {
    await pumpSession(tester);
    await openSettings(tester);
    expect(timer(tester).selected, {5});

    await tester.tap(inSheet('10 秒'));
    await tester.pumpAndSettle();
    expect(timer(tester).selected, {10});
    expect(countdownText('10'), findsOneWidget);

    await tester.tap(inSheet('3 秒'));
    await tester.pumpAndSettle();
    expect(timer(tester).selected, {3});
    expect(countdownText('3'), findsOneWidget);
    expect(countdownText('10'), findsNothing);

    // 「關」：右上角不再顯示倒數秒數。
    await tester.tap(inSheet('關'));
    await tester.pumpAndSettle();
    expect(timer(tester).selected, {0});
    expect(countdownText('3'), findsNothing);
    await closeSettings(tester);
  });

  testWidgets('自動倒數預設關閉，快門在未接相機時顯示示意提示', (tester) async {
    await pumpSession(tester);

    await openSettings(tester);
    final toggle = tester.widget<Switch>(
      find.byKey(CaptureSessionKeys.autoCountdown),
    );
    expect(toggle.value, isFalse);
    await closeSettings(tester);
    await pickInSettings(tester, '關');

    await tester.tap(find.byKey(CaptureSessionKeys.shutter));
    await tester.pump();
    expect(find.textContaining('示意畫面'), findsOneWidget);
  });

  testWidgets('帶入姿勢 id 時名牌顯示該姿勢，關閉後回到首頁', (tester) async {
    router.dispose();
    router = createAppRouter(
      initialLocation: Routes.captureSessionFor('street-walk-turn'),
    );
    await pumpSession(tester);
    expect(find.text('街頭回頭走 · 腳架模式'), findsOneWidget);

    await tester.tap(find.byKey(CaptureSessionKeys.close));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.home), findsOneWidget);
  });
}
