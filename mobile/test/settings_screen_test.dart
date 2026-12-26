import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/capture/capture_settings.dart';
import 'package:posego/core/capture/composition_guide_settings.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/capture_overlays.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/me/me_dialogs.dart';
import 'package:posego/features/me/me_screen.dart';
import 'package:posego/features/me/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/capture_settings.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late SharedPreferences prefs;
  late AppServices services;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    router = createAppRouter(initialLocation: Routes.settings);
    services = fakeServices(
      gateway: FakeCameraPermissionGateway(
        currentStatus: CameraPermissionStatus.granted,
      ),
      captureSettings: CaptureSettings(
        store: SharedPrefsCaptureSettingsStore(prefs),
      ),
    );
  });
  tearDown(() => router.dispose());

  Future<void> pump(WidgetTester tester) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(PoseGoApp(services: services, router: router));
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Key key) async {
    await tester.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
  }

  test('CaptureSettings 預設值與持久化', () {
    final a = CaptureSettings(store: SharedPrefsCaptureSettingsStore(prefs));
    expect(a.countdownSeconds, 5);
    expect(a.burst, 1);
    expect(a.grid, isTrue);
    expect(a.mirrorFront, isTrue);
    a.setCountdownSeconds(0);
    a.setBurst(3);
    a.setGrid(false);
    a.setMirrorFront(false);
    final b = CaptureSettings(store: SharedPrefsCaptureSettingsStore(prefs));
    expect(
      b.values,
      const CaptureSettingsValues(
        countdownSeconds: 0,
        burst: 3,
        grid: false,
        mirrorFront: false,
      ),
    );
  });

  testWidgets('設定頁五組分區都在，開關可切換且持久化', (tester) async {
    await pump(tester);
    expect(find.byKey(ScreenKeys.settings), findsOneWidget);
    // 清單是惰性建構，第一屏只看得到「拍攝」；其餘分組在下面逐一捲到時驗證。
    expect(find.text('拍攝'), findsWidgets);
    // 倒數改成「關」、連拍 3 張
    await tester.tap(find.text('關').first);
    await tester.pump();
    await tester.tap(find.text('3 張'));
    await tester.pump();
    expect(prefs.getInt(SharedPrefsCaptureSettingsStore.countdownKey), 0);
    expect(prefs.getInt(SharedPrefsCaptureSettingsStore.burstKey), 3);
    // 格線、鏡像
    await reveal(tester, SettingsKeys.grid);
    await tester.tap(find.byKey(SettingsKeys.grid));
    await tester.pumpAndSettle();
    expect(prefs.getBool(SharedPrefsCaptureSettingsStore.gridKey), isFalse);
    await reveal(tester, SettingsKeys.mirrorFront);
    await tester.tap(find.byKey(SettingsKeys.mirrorFront));
    await tester.pumpAndSettle();
    expect(prefs.getBool(SharedPrefsCaptureSettingsStore.mirrorKey), isFalse);
    // 同意、無障礙、資料來源的開關都搬過來了
    for (final key in [
      MeScreenKeys.liveCoach,
      MeScreenKeys.cloudAnalysis,
      MeScreenKeys.photoLocation,
      MeScreenKeys.voice,
      MeScreenKeys.haptics,
      MeScreenKeys.largeText,
      MeKeys.clearPhotos,
    ]) {
      await reveal(tester, key);
      expect(find.byKey(key), findsOneWidget, reason: '$key');
    }
    // 「語言」同時是分組標題與項目標題，用分組標題元件找。
    await tester.scrollUntilVisible(
      find.widgetWithText(MeSectionHeader, '語言'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.widgetWithText(MeSectionHeader, '資料'), findsOneWidget);
    expect(find.widgetWithText(MeSectionHeader, '語言'), findsOneWidget);
  });

  testWidgets('構圖輔助預設模式：選黃金螺旋後寫入設定，選自動回到 null', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(SettingsKeys.compositionDefault));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(SettingsKeys.compositionOption(CompositionMode.goldenSpiral)),
    );
    await tester.pumpAndSettle();
    expect(
      services.compositionGuide.chosen.value,
      CompositionMode.goldenSpiral,
    );
    expect(find.text('黃金螺旋'), findsOneWidget);
    await tester.tap(find.byKey(SettingsKeys.compositionDefault));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SettingsKeys.compositionOption(null)));
    await tester.pumpAndSettle();
    expect(services.compositionGuide.chosen.value, isNull);
  });

  testWidgets('拍攝畫面讀設定頁的倒數與連拍；格線關閉時三分法不畫九宮格；面板改動寫回設定', (tester) async {
    services.captureSettings.setCountdownSeconds(0);
    services.captureSettings.setBurst(5);
    services.captureSettings.setGrid(false);
    router.dispose();
    router = createAppRouter(initialLocation: Routes.captureSession);
    await pump(tester);
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);

    final painter =
        tester
                .widget<CustomPaint>(
                  find.byKey(CaptureSessionKeys.compositionOverlay),
                )
                .painter
            as CompositionGuidePainter;
    expect(painter.showGrid, isFalse);
    // 右上角倒數貼紙在「關」時不顯示。
    expect(find.byKey(CaptureSessionKeys.countdown), findsNothing);

    await openCaptureSettings(tester);
    expect(
      tester
          .widget<SegmentedButton<int>>(find.byKey(CaptureControlKeys.timer))
          .selected,
      {0},
    );
    expect(
      tester
          .widget<SegmentedButton<int>>(find.byKey(CaptureControlKeys.burst))
          .selected,
      {5},
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(CaptureControlKeys.timer),
        matching: find.text('10 秒'),
      ),
    );
    await tester.pump();
    await closeCaptureSettings(tester);
    expect(services.captureSettings.countdownSeconds, 10);
    expect(prefs.getInt(SharedPrefsCaptureSettingsStore.countdownKey), 10);
  });
}
