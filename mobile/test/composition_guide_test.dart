import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/capture/composition_guide_settings.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/features/capture/capture_overlays.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  group('CompositionGuideSettings', () {
    test('依姿勢 slug 猜預設模式，沒有線索就三分法', () {
      CompositionMode of(String slug) =>
          CompositionGuideSettings.defaultFor(PoseCatalog.byId(slug));
      expect(of('landmark-arch-frame'), CompositionMode.frameInFrame);
      expect(of('mountain-trail-walk'), CompositionMode.leadingLines);
      expect(of('landmark-pillar-stand'), CompositionMode.centerSymmetry);
      expect(of('mountain-peak-jump'), CompositionMode.diagonal);
      expect(of('beach-look-back'), CompositionMode.thirds);
      expect(CompositionGuideSettings.defaultFor(null), CompositionMode.thirds);
    });

    test('使用者選了就用使用者的，選「自動」回到依姿勢；選擇會存起來', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = CompositionGuideSettings(
        store: SharedPrefsCompositionGuideStore(prefs),
      );
      final arch = PoseCatalog.byId('landmark-arch-frame');
      expect(settings.modeFor(arch), CompositionMode.frameInFrame);

      settings.choose(CompositionMode.goldenSpiral);
      expect(settings.modeFor(arch), CompositionMode.goldenSpiral);
      expect(prefs.getString(SharedPrefsCompositionGuideStore.key), 'spiral');

      final reloaded = CompositionGuideSettings(
        store: SharedPrefsCompositionGuideStore(prefs),
      );
      expect(reloaded.chosen.value, CompositionMode.goldenSpiral);

      settings.choose(null);
      expect(settings.modeFor(arch), CompositionMode.frameInFrame);
      expect(prefs.getString(SharedPrefsCompositionGuideStore.key), isNull);
    });
  });

  group('CompositionGuidePainter', () {
    testWidgets('每種模式都能畫（含翻轉螺旋與臉在交點上），不丟例外', (tester) async {
      for (final mode in CompositionMode.values) {
        for (final flipped in [false, true]) {
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox(
                width: 390,
                height: 844,
                child: CustomPaint(
                  painter: CompositionGuidePainter(
                    mode: mode,
                    color: Colors.white,
                    accent: Colors.yellow,
                    face: const Offset(1 / 3, 1 / 3),
                    frameAspectRatio: 3 / 4,
                    onTarget: true,
                    spiralFlipped: flipped,
                  ),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull, reason: '$mode $flipped');
        }
      }
    });

    test('臉離三分法交點在畫面寬 6% 內才算在交點上', () {
      const size = Size(390, 844);
      // 沒有長寬比時直接按畫面比例投影。
      expect(
        CompositionGuidePainter.faceOnThirds(
          const Offset(1 / 3, 1 / 3),
          null,
          size,
        ),
        isTrue,
      );
      expect(
        CompositionGuidePainter.faceOnThirds(
          const Offset(0.5, 0.5),
          null,
          size,
        ),
        isFalse,
      );
      expect(CompositionGuidePainter.faceOnThirds(null, null, size), isFalse);
    });
  });

  group('拍攝畫面', () {
    late GoRouter router;
    late AppServices services;

    setUp(() {
      router = createAppRouter();
      services = fakeServices(
        gateway: FakeCameraPermissionGateway(
          currentStatus: CameraPermissionStatus.granted,
        ),
      );
    });
    tearDown(() => router.dispose());

    Future<void> pump(WidgetTester tester, String slug) async {
      useZhTwPhone(tester);
      await tester.pumpWidget(PoseGoApp(services: services, router: router));
      await tester.pumpAndSettle();
      router.push(Routes.captureSessionFor(slug));
      await tester.pumpAndSettle();
    }

    CompositionGuidePainter painter(WidgetTester tester) =>
        tester
                .widget<CustomPaint>(
                  find.byKey(CaptureSessionKeys.compositionOverlay),
                )
                .painter
            as CompositionGuidePainter;

    testWidgets('預設「自動」依姿勢選模式，切換列與提示都在；選別的模式會換線與提示', (tester) async {
      await pump(tester, 'landmark-arch-frame');
      expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
      expect(find.byKey(CaptureSessionKeys.compositionBar), findsOneWidget);
      expect(painter(tester).mode, CompositionMode.frameInFrame);
      expect(find.text('自動（框中框）'), findsOneWidget);
      expect(find.text('用門、窗或拱門把人框在框裡'), findsOneWidget);

      await tester.tap(
        find.byKey(CaptureSessionKeys.compositionChip(CompositionMode.thirds)),
      );
      await tester.pumpAndSettle();
      expect(painter(tester).mode, CompositionMode.thirds);
      expect(find.text('把臉放到任一個圓圈上'), findsOneWidget);
      expect(services.compositionGuide.chosen.value, CompositionMode.thirds);

      await tester.tap(
        find.byKey(CaptureSessionKeys.compositionChip(CompositionMode.off)),
      );
      await tester.pumpAndSettle();
      expect(painter(tester).mode, CompositionMode.off);
      expect(find.byKey(CaptureSessionKeys.compositionHint), findsNothing);
    });

    testWidgets('黃金螺旋模式多一顆「翻轉」鍵，按了方向反過來', (tester) async {
      await pump(tester, 'beach-look-back');
      await tester.tap(
        find.byKey(
          CaptureSessionKeys.compositionChip(CompositionMode.goldenSpiral),
        ),
      );
      await tester.pumpAndSettle();
      expect(painter(tester).spiralFlipped, isFalse);
      // 切換列是橫向清單，翻轉鍵在最右邊，要先橫向捲到它。
      await tester.scrollUntilVisible(
        find.byKey(const Key('capture.composition.flip')),
        80,
        scrollable: find.descendant(
          of: find.byKey(CaptureSessionKeys.compositionBar),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.byKey(const Key('capture.composition.flip')));
      await tester.pumpAndSettle();
      expect(painter(tester).spiralFlipped, isTrue);
    });
  });
}
