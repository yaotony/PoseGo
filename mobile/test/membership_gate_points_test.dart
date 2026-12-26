import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/capture/composition_guide_settings.dart';
import 'package:posego/core/membership/membership_gate.dart';
import 'package:posego/core/membership/membership_policy.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/capture_overlays.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/gallery/gallery_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_sticker.dart';

import 'helpers/capture_settings.dart';
import 'helpers/fake_store_client.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

/// 會員閘門（#96）的接點：圖鑑、姿勢詳情、構圖列、拍攝設定面板。
/// 預設的 fakeServices 是會員；這裡明確傳入免費或會員的閘門。
void main() {
  late GoRouter router;

  // 第一個不在免費清單裡的海邊女生姿勢（圖鑑預設就是 1 人・女生、海邊）。
  final lockedSlug = PoseCatalog.all
      .firstWhere(
        (p) =>
            p.scene == PoseScene.beach &&
            p.gender == PoseGender.female &&
            !MembershipPolicy.freePoseSlugs.contains(p.slug),
      )
      .slug;
  final freeSlug = PoseCatalog.defaultPoseId;

  void initRouter(String location) {
    router = createAppRouter(initialLocation: location);
    addTearDown(router.dispose);
  }

  Future<void> pumpApp(
    WidgetTester tester,
    MembershipGate gate, {
    bool cameraGranted = false,
    CompositionGuideSettings? compositionGuide,
  }) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(
          membership: gate,
          compositionGuide: compositionGuide,
          gateway: FakeCameraPermissionGateway(
            currentStatus: cameraGranted
                ? CameraPermissionStatus.granted
                : CameraPermissionStatus.unknown,
          ),
        ),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  final galleryScrollable = find
      .descendant(
        of: find.byKey(GalleryKeys.list),
        matching: find.byType(Scrollable),
      )
      .first;

  Finder badgeOn(String slug) => find.descendant(
    of: find.byKey(GalleryKeys.pose(slug)),
    matching: find.byKey(PoseLockBadge.badgeKey),
  );

  group('圖鑑', () {
    testWidgets('免費：非免費姿勢有鎖頭，點了進訂閱頁；免費姿勢沒有鎖頭', (tester) async {
      initRouter(Routes.gallery);
      await pumpApp(tester, freeMembershipGate());

      expect(badgeOn(freeSlug), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(GalleryKeys.pose(lockedSlug)),
        200,
        scrollable: galleryScrollable,
      );
      await tester.drag(galleryScrollable, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(badgeOn(lockedSlug), findsOneWidget);

      await tester.tap(find.byKey(GalleryKeys.pose(lockedSlug)));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.membership), findsOneWidget);
      expect(find.byKey(ScreenKeys.poseDetail), findsNothing);
    });

    testWidgets('免費姿勢照常進詳情', (tester) async {
      initRouter(Routes.gallery);
      await pumpApp(tester, freeMembershipGate());
      await tester.tap(find.byKey(GalleryKeys.pose(freeSlug)));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    });

    testWidgets('會員：沒有鎖頭，點了進姿勢詳情', (tester) async {
      initRouter(Routes.gallery);
      await pumpApp(tester, MembershipGate.member());

      await tester.scrollUntilVisible(
        find.byKey(GalleryKeys.pose(lockedSlug)),
        200,
        scrollable: galleryScrollable,
      );
      await tester.drag(galleryScrollable, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(find.byKey(PoseLockBadge.badgeKey), findsNothing);
      await tester.tap(find.byKey(GalleryKeys.pose(lockedSlug)));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    });

    testWidgets('購買完成、閘門變會員後，鎖頭立刻消失', (tester) async {
      initRouter(Routes.gallery);
      final gate = freeMembershipGate();
      await pumpApp(tester, gate);
      expect(find.byKey(PoseLockBadge.badgeKey), findsWidgets);

      gate.applyServerStatus(activeYearly());
      await tester.pumpAndSettle();
      expect(find.byKey(PoseLockBadge.badgeKey), findsNothing);
    });
  });

  group('姿勢詳情', () {
    testWidgets('免費：鎖住的姿勢拍攝按鈕改成加入會員，點了進訂閱頁', (tester) async {
      initRouter(Routes.poseDetail(lockedSlug));
      await pumpApp(tester, freeMembershipGate());

      expect(find.text('加入會員解鎖此姿勢'), findsOneWidget);
      expect(find.text('用這個姿勢拍'), findsNothing);
      await tester.tap(find.byKey(PoseDetailKeys.capture));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.membership), findsOneWidget);
    });

    testWidgets('免費姿勢與會員：照常顯示「用這個姿勢拍」', (tester) async {
      initRouter(Routes.poseDetail(freeSlug));
      await pumpApp(tester, freeMembershipGate());
      expect(find.text('用這個姿勢拍'), findsOneWidget);

      initRouter(Routes.poseDetail(lockedSlug));
      await pumpApp(tester, MembershipGate.member());
      expect(find.text('用這個姿勢拍'), findsOneWidget);
    });
  });

  group('拍攝畫面', () {
    final barScrollable = find
        .descendant(
          of: find.byKey(CaptureSessionKeys.compositionBar),
          matching: find.byType(Scrollable),
        )
        .first;

    CompositionMode? painterMode(WidgetTester tester) {
      final paint = tester.widget<CustomPaint>(
        find.byKey(CaptureSessionKeys.compositionOverlay),
      );
      return (paint.painter! as CompositionGuidePainter).mode;
    }

    testWidgets('構圖列：付費模式的 chip 有鎖頭，點了進訂閱頁，不改目前模式', (tester) async {
      initRouter(Routes.captureSession);
      await pumpApp(tester, freeMembershipGate(), cameraGranted: true);

      for (final mode in CompositionMode.values) {
        final chip = find.byKey(CaptureSessionKeys.compositionChip(mode));
        await tester.scrollUntilVisible(chip, 80, scrollable: barScrollable);
        final lock = find.descendant(
          of: chip,
          matching: find.byIcon(Icons.lock_rounded),
        );
        expect(
          lock,
          MembershipPolicy.freeCompositionModes.contains(mode)
              ? findsNothing
              : findsOneWidget,
          reason: mode.name,
        );
      }

      final before = painterMode(tester);
      final spiral = find.byKey(
        CaptureSessionKeys.compositionChip(CompositionMode.goldenSpiral),
      );
      await tester.scrollUntilVisible(spiral, 80, scrollable: barScrollable);
      await tester.ensureVisible(spiral);
      await tester.pumpAndSettle();
      await tester.tap(spiral);
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.membership), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(painterMode(tester), before);
    });

    testWidgets('「自動」不會解析成付費模式', (tester) async {
      final paidPose = PoseCatalog.all.firstWhere(
        (p) => !MembershipPolicy.freeCompositionModes.contains(
          CompositionGuideSettings.defaultFor(p),
        ),
      );
      initRouter(Routes.captureSessionFor(paidPose.slug));
      await pumpApp(tester, freeMembershipGate(), cameraGranted: true);

      expect(painterMode(tester), CompositionMode.thirds);
      final autoChip = tester.widget<ChoiceChip>(
        find.byKey(CaptureSessionKeys.compositionChip(null)),
      );
      expect((autoChip.label as Text).data, '自動（三分法）');
    });

    testWidgets('會員過期後，之前選的付費模式退回三分法，「自動」晶片亮起', (tester) async {
      initRouter(Routes.captureSession);
      await pumpApp(
        tester,
        freeMembershipGate(),
        cameraGranted: true,
        compositionGuide: CompositionGuideSettings()
          ..choose(CompositionMode.goldenSpiral),
      );

      expect(painterMode(tester), CompositionMode.thirds);
      final autoChip = tester.widget<ChoiceChip>(
        find.byKey(CaptureSessionKeys.compositionChip(null)),
      );
      expect(autoChip.selected, isTrue);
    });

    testWidgets('會員：付費模式照常使用', (tester) async {
      final paidPose = PoseCatalog.all.firstWhere(
        (p) => !MembershipPolicy.freeCompositionModes.contains(
          CompositionGuideSettings.defaultFor(p),
        ),
      );
      initRouter(Routes.captureSessionFor(paidPose.slug));
      await pumpApp(tester, MembershipGate.member(), cameraGranted: true);

      expect(
        painterMode(tester),
        CompositionGuideSettings.defaultFor(paidPose),
      );
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
    });

    testWidgets('連拍 3 張導到訂閱頁；自動倒數上鎖；手動倒數秒數不鎖', (tester) async {
      initRouter(Routes.captureSession);
      await pumpApp(tester, freeMembershipGate(), cameraGranted: true);

      await openCaptureSettings(tester);
      final sheet = find.byKey(CaptureControlKeys.settingsSheet);
      // 連拍 3、5 張有鎖頭，1 張沒有；自動倒數有鎖頭並顯示「會員專屬」。
      expect(
        find.descendant(of: sheet, matching: find.byIcon(Icons.lock_rounded)),
        findsNWidgets(3),
      );
      expect(find.text('會員專屬'), findsOneWidget);
      final autoSwitch = tester.widget<Switch>(
        find.byKey(CaptureControlKeys.autoCountdown),
      );
      expect(autoSwitch.value, isFalse);

      // 手動倒數秒數可以改。
      await tester.tap(find.descendant(of: sheet, matching: find.text('10 秒')));
      await tester.pump();

      // 點自動倒數開關：關掉面板、進訂閱頁。
      await tester.tap(find.byKey(CaptureControlKeys.autoCountdown));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.membership), findsOneWidget);
    });

    testWidgets('點連拍 3 張：進訂閱頁，連拍張數不變', (tester) async {
      initRouter(Routes.captureSession);
      await pumpApp(tester, freeMembershipGate(), cameraGranted: true);

      await openCaptureSettings(tester);
      await tester.tap(
        find.descendant(
          of: find.byKey(CaptureControlKeys.settingsSheet),
          matching: find.text('3 張'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.membership), findsOneWidget);
    });

    testWidgets('會員：連拍可以選 3 張，不會導頁', (tester) async {
      initRouter(Routes.captureSession);
      await pumpApp(tester, MembershipGate.member(), cameraGranted: true);

      await pickCaptureSetting(tester, '3 張');
      expect(find.byKey(ScreenKeys.membership), findsNothing);
      await openCaptureSettings(tester);
      final burst = tester.widget<SegmentedButton<int>>(
        find.byKey(CaptureControlKeys.burst),
      );
      expect(burst.selected, {3});
    });
  });
}
