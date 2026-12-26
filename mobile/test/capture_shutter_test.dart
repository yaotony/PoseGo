import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/accessibility/accessibility_settings.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/capture/photo_store.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/capture_review_screen.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late PhotoCameraService camera;
  late InMemoryPhotoStore store;
  late List<String> haptics;

  setUp(() {
    camera = PhotoCameraService();
    store = InMemoryPhotoStore();
    haptics = [];
    router = createAppRouter(initialLocation: Routes.captureSession);
  });

  tearDown(() => router.dispose());

  Future<void> pumpSession(
    WidgetTester tester, {
    AccessibilitySettings? accessibility,
  }) async {
    useZhTwPhone(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(
          gateway: FakeCameraPermissionGateway(
            currentStatus: CameraPermissionStatus.granted,
          ),
          camera: camera,
          photoStore: store,
          accessibility: accessibility,
        ),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  SegmentedButton<int> segmented(WidgetTester tester, Key key) =>
      tester.widget(find.byKey(key));

  Finder bigCountdown(String value) => find.descendant(
    of: find.byKey(CaptureControlKeys.countdownBig),
    matching: find.text(value),
  );

  Future<void> selectSeconds(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
  }

  group('倒數', () {
    testWidgets('開始倒數後大字顯示剩餘秒數，並每秒遞減', (tester) async {
      await pumpSession(tester);
      await selectSeconds(tester, '3 秒');

      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump();
      expect(bigCountdown('3'), findsOneWidget);
      expect(find.byKey(CaptureControlKeys.cancelCountdown), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(bigCountdown('2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(bigCountdown('1'), findsOneWidget);
      expect(camera.captureCalls, 0);

      // 倒數歸零：拍照、觸覺回饋、進入檢視頁。
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(camera.captureCalls, 1);
      expect(haptics, ['HapticFeedbackType.heavyImpact']);
      expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
    });

    testWidgets('在「我的」關閉觸覺回饋後，倒數拍照不再震動', (tester) async {
      // 拍攝畫面已開啟時才關閉，確認是每次發出前才讀設定。
      final accessibility = AccessibilitySettings();
      await pumpSession(tester, accessibility: accessibility);
      await selectSeconds(tester, '3 秒');
      accessibility.setHaptics(false);

      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(camera.captureCalls, 1);
      expect(haptics, isEmpty);
      expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
    });

    testWidgets('倒數中可取消，取消後不會拍照也沒有觸覺回饋', (tester) async {
      await pumpSession(tester);
      await selectSeconds(tester, '3 秒');

      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump(const Duration(seconds: 1));
      expect(bigCountdown('2'), findsOneWidget);

      await tester.tap(find.byKey(CaptureControlKeys.cancelCountdown));
      await tester.pump();
      expect(find.byKey(CaptureControlKeys.countdownBig), findsNothing);
      expect(find.text('已取消倒數，沒有拍照。'), findsOneWidget);

      // 再等超過原本的剩餘時間：仍不會拍。
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(camera.captureCalls, 0);
      expect(haptics, isEmpty);
      expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
      expect(find.byKey(ScreenKeys.captureReview), findsNothing);
    });

    testWidgets('取消後可以重新倒數並拍照', (tester) async {
      await pumpSession(tester);
      await selectSeconds(tester, '3 秒');

      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(CaptureControlKeys.cancelCountdown));
      await tester.pump();

      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump();
      expect(bigCountdown('3'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(camera.captureCalls, 1);
      expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
    });

    testWidgets('倒數中秒數與連拍張數鎖定，不能更改', (tester) async {
      await pumpSession(tester);
      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump();

      expect(
        segmented(tester, CaptureControlKeys.timer).onSelectionChanged,
        isNull,
      );
      expect(
        segmented(tester, CaptureControlKeys.burst).onSelectionChanged,
        isNull,
      );

      await tester.tap(find.byKey(CaptureControlKeys.cancelCountdown));
      await tester.pump();
      expect(
        segmented(tester, CaptureControlKeys.timer).onSelectionChanged,
        isNotNull,
      );
      // 讓已取消的倒數 stream 把最後一個計時器跑完。
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('倒數中按手動快門：取消倒數並立刻拍，只拍一次', (tester) async {
      await pumpSession(tester);
      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pumpAndSettle();
      expect(camera.captureCalls, 1);
      expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);

      // 原本的倒數不會在稍後又拍一次。
      router.pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
      expect(camera.captureCalls, 1);
    });

    testWidgets('倒數中離開 App（進背景）會取消倒數', (tester) async {
      await pumpSession(tester);
      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump(const Duration(seconds: 1));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(camera.captureCalls, 0);
      expect(find.byKey(CaptureControlKeys.countdownBig), findsNothing);
    });
  });

  group('連拍與手動快門', () {
    testWidgets('預設連拍 1 張，分段提供 1／3／5 張', (tester) async {
      await pumpSession(tester);
      expect(segmented(tester, CaptureControlKeys.burst).selected, {1});
      for (final label in ['1 張', '3 張', '5 張']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    for (final n in [1, 3, 5]) {
      testWidgets('手動快門連拍 $n 張，檢視頁張數正確且依拍攝順序', (tester) async {
        await pumpSession(tester);
        await tester.tap(find.text('$n 張'));
        await tester.pump();

        await tester.tap(find.byKey(CaptureControlKeys.shutter));
        await tester.pumpAndSettle();

        expect(camera.photosTaken, n);
        expect(store.photos.map((p) => p.id), [
          for (var i = 1; i <= n; i++) 'shot-$i',
        ]);
        expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
        expect(find.text('1 / $n'), findsOneWidget);
        // 每張照片拍下的瞬間都有觸覺回饋。
        expect(haptics.length, n);
      });
    }

    testWidgets('倒數結束後也依選擇的張數連拍', (tester) async {
      await pumpSession(tester);
      await selectSeconds(tester, '3 秒');
      await tester.tap(find.text('3 張'));
      await tester.pump();

      await tester.tap(find.byKey(CaptureControlKeys.startCountdown));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(camera.photosTaken, 3);
      expect(find.text('1 / 3'), findsOneWidget);
    });

    testWidgets('相機沒開時快門仍可按，給提示而不是停用', (tester) async {
      await pumpSession(tester);
      await camera.dispose();

      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pump();
      expect(find.text('相機還沒準備好，請稍候再按一次。'), findsOneWidget);
      expect(camera.captureCalls, 0);
    });

    testWidgets('從檢視頁回到拍攝畫面後可以繼續拍', (tester) async {
      await pumpSession(tester);
      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);

      await tester.tap(find.byKey(CaptureReviewKeys.done));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);

      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pumpAndSettle();
      expect(camera.captureCalls, 2);
    });
  });
}
