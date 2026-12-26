import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/app/theme/posego_palette.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/features/capture/capture_session_screen.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;

  setUp(() => router = createAppRouter(initialLocation: Routes.captureSession));
  tearDown(() => router.dispose());

  Future<void> pumpSession(WidgetTester tester) async {
    useZhTwPhone(tester);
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

  Finder countdownText(String value) => find.descendant(
    of: find.byKey(CaptureSessionKeys.countdown),
    matching: find.text(value),
  );

  testWidgets('拍攝畫面顯示預覽導引、倒數、修正提示與控制列', (tester) async {
    await pumpSession(tester);

    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.skeleton), findsOneWidget);
    expect(find.text('海邊回眸 · 腳架模式'), findsOneWidget);
    expect(countdownText('5'), findsOneWidget);
    expect(find.text('左肩再放低一點'), findsOneWidget);
    expect(find.text('全身都在框裡了'), findsOneWidget);
    // 紅底提示用白字（對比 3.4:1，18px 900 屬大字）。
    final adjust = tester.widget<Text>(find.text('左肩再放低一點'));
    expect(adjust.style?.color, PoseGoPalette.sticker.stickerEdge);

    for (final label in ['3 秒', '5 秒', '10 秒']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byKey(CaptureSessionKeys.close), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.flip), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.shutter), findsOneWidget);
    expect(find.text('拍'), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.autoCountdown), findsOneWidget);
    expect(find.text('穩定後自動倒數'), findsOneWidget);
  });

  testWidgets('計時器分段切換會改變選取狀態與倒數顯示', (tester) async {
    await pumpSession(tester);
    expect(timer(tester).selected, {5});

    await tester.tap(find.text('10 秒'));
    await tester.pumpAndSettle();
    expect(timer(tester).selected, {10});
    expect(countdownText('10'), findsOneWidget);

    await tester.tap(find.text('3 秒'));
    await tester.pumpAndSettle();
    expect(timer(tester).selected, {3});
    expect(countdownText('3'), findsOneWidget);
    expect(countdownText('10'), findsNothing);
  });

  testWidgets('自動倒數開關可切換，快門在未接相機時顯示示意提示', (tester) async {
    await pumpSession(tester);

    Switch toggle() =>
        tester.widget(find.byKey(CaptureSessionKeys.autoCountdown));
    expect(toggle().value, isTrue);
    await tester.tap(find.byKey(CaptureSessionKeys.autoCountdown));
    await tester.pumpAndSettle();
    expect(toggle().value, isFalse);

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
