import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/app/theme/app_theme.dart';
import 'package:posego/app/theme/posego_palette.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/features/capture/capture_onboarding_screen.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_photo.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;
  late AppServices services;

  setUp(() {
    router = createAppRouter();
    services = fakeServices();
  });
  tearDown(() => router.dispose());

  Future<void> pumpDetail(WidgetTester tester, String slug) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(PoseGoApp(services: services, router: router));
    await tester.pumpAndSettle();
    router.push(Routes.poseDetail(slug));
    await tester.pumpAndSettle();
  }

  testWidgets('詳情顯示大圖、姿勢名、規格、四段說明、骨架與紅色主要動作', (tester) async {
    await pumpDetail(tester, 'wall-arms-up');

    expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    expect(find.byKey(PoseDetailKeys.photo), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data, '靠牆張手');
    expect(find.text('BEGINNER · 男生'), findsOneWidget);
    for (final tag in ['城市', '1 人・男生', '初學者', '全身']) {
      expect(find.text(tag), findsOneWidget, reason: '缺少規格標籤：$tag');
    }

    final sections = {
      PoseDetailKeys.body: 'BODY · 身體怎麼擺',
      PoseDetailKeys.camera: 'CAMERA · 相機擺位',
      PoseDetailKeys.framing: 'FRAMING · 構圖提示',
      PoseDetailKeys.safety: 'SAFETY · 安全注意',
    };
    for (final MapEntry(key: key, value: title) in sections.entries) {
      await tester.scrollUntilVisible(find.byKey(key), 200);
      expect(
        find.descendant(of: find.byKey(key), matching: find.text(title)),
        findsOneWidget,
      );
    }
    expect(find.byKey(PoseDetailKeys.skeleton), findsOneWidget);
    expect(find.textContaining('雙臂往斜上方伸直'), findsOneWidget);
    expect(find.textContaining('冷氣機'), findsOneWidget);

    final button = tester.widget<FilledButton>(
      find.byKey(PoseDetailKeys.capture),
    );
    expect(
      button.style?.backgroundColor?.resolve({}),
      const Color(0xFFFF4747),
      reason: '主要動作用紅色',
    );
    expect(find.text('用這個姿勢拍'), findsOneWidget);
  });

  testWidgets('示範照缺檔時顯示佔位，不會崩潰', (tester) async {
    // 32 張示範照都已到齊，用一個沒有圖檔的假姿勢驗證 errorBuilder。
    const missing = Pose(
      slug: 'no-such-photo',
      scene: PoseScene.other,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      tone: StickerTone.grape,
    );
    expect(File(missing.imageAsset).existsSync(), isFalse);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: SizedBox(
            width: 240,
            height: 300,
            child: PosePhoto(pose: missing),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(PosePhotoPlaceholder), findsOneWidget);
  });

  test('catalog 的 32 張示範照（1x 與 3.0x）都已放進 mobile/assets/poses', () {
    for (final pose in PoseCatalog.all) {
      final name = pose.imageAsset.split('/').last;
      expect(File(pose.imageAsset).existsSync(), isTrue, reason: '缺 1x：$name');
      expect(
        File('assets/poses/3.0x/$name').existsSync(),
        isTrue,
        reason: '缺 3.0x：$name',
      );
    }
  });

  testWidgets('「用這個姿勢拍」走完 onboarding 後進拍攝畫面並帶入姿勢名', (tester) async {
    await pumpDetail(tester, 'garden-twirl');

    await tester.tap(find.byKey(PoseDetailKeys.capture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureOnboarding), findsOneWidget);

    // 已允許相機：onboarding 最後一步直接進拍攝畫面。
    (services.cameraPermission as FakeCameraPermissionGateway).currentStatus =
        CameraPermissionStatus.granted;
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(OnboardingKeys.next));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(OnboardingKeys.finish));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(find.text('花園轉圈 · 腳架模式'), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.poseLabel), findsOneWidget);
  });

  testWidgets('走完過 onboarding 時直接進拍攝畫面', (tester) async {
    services.captureOnboarding.markCompleted();
    // 拍攝畫面進來會先查權限（#31），未允許會轉到權限說明頁。
    (services.cameraPermission as FakeCameraPermissionGateway).currentStatus =
        CameraPermissionStatus.granted;
    await pumpDetail(tester, 'other-skateboard');

    await tester.tap(find.byKey(PoseDetailKeys.capture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(find.text('滑板腋下 · 腳架模式'), findsOneWidget);
  });

  testWidgets('32 個姿勢都能開啟詳情並顯示姿勢名', (tester) async {
    await pumpDetail(tester, PoseCatalog.all.first.slug);
    for (final pose in PoseCatalog.all) {
      router.go(Routes.poseDetail(pose.slug));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: pose.slug);
      expect(
        find.byKey(PoseDetailKeys.name),
        findsOneWidget,
        reason: pose.slug,
      );
    }
  });

  testWidgets('找不到的姿勢顯示空狀態', (tester) async {
    await pumpDetail(tester, 'city-007');
    expect(find.byKey(PoseDetailKeys.notFound), findsOneWidget);
    expect(find.textContaining('city-007'), findsOneWidget);
    expect(find.byKey(PoseDetailKeys.capture), findsNothing);
  });
}
