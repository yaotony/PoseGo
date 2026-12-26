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
import 'package:posego/l10n/app_localizations.dart';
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

  Future<void> pumpPhoto(WidgetTester tester, Pose pose, Size size) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox.fromSize(
              size: size,
              child: PosePhoto(pose: pose),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('示範照缺檔時顯示佔位：骨架、姿勢名與「示範照準備中」，不會崩潰', (tester) async {
    // 用一個沒有圖檔的假姿勢驗證 errorBuilder（示範照分批到，缺圖是常態）。
    const missing = Pose(
      slug: 'no-such-photo',
      scene: PoseScene.other,
      gender: PoseGender.female,
      difficulty: PoseDifficulty.beginner,
      framing: PoseFraming.full,
      style: PoseStyle.natural,
      cameraAngle: CameraAngle.eyeLevel,
      tone: StickerTone.grape,
    );
    expect(File(missing.imageAsset).existsSync(), isFalse);

    // 大圖（姿勢詳情）：顯示姿勢名（找不到文案時用 slug）。
    await pumpPhoto(tester, missing, const Size(320, 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(PosePhotoPlaceholder), findsOneWidget);
    expect(find.text('no-such-photo'), findsOneWidget);
    expect(find.text('示範照準備中'), findsOneWidget);

    // 小圖（貼紙裡）：不重複姿勢名，只留骨架與說明。
    await pumpPhoto(tester, missing, const Size(120, 140));
    expect(tester.takeException(), isNull);
    expect(find.text('no-such-photo'), findsNothing);
    expect(find.text('示範照準備中'), findsOneWidget);
  });

  test('已同步的示範照 1x 與 3.0x 成對且已壓縮；最早 32 式都在；mobile/assets 不超過 60 MB', () {
    for (final pose in PoseCatalog.all) {
      final name = pose.imageAsset.split('/').last;
      final lo = File(pose.imageAsset);
      final hi = File('assets/poses/3.0x/$name');
      expect(lo.existsSync(), hi.existsSync(), reason: '1x 與 3.0x 要成對：$name');
      if (!hi.existsSync()) continue;
      // 最長邊 1080／360、JPEG 品質 75 時遠低於這兩個上限（見 sync_pose_assets.py）。
      expect(hi.lengthSync(), lessThan(400 * 1024), reason: '3.0x 未壓縮：$name');
      expect(lo.lengthSync(), lessThan(60 * 1024), reason: '1x 未壓縮：$name');
    }
    for (final slug in const [
      'beach-look-back',
      'wall-arms-up',
      'garden-twirl',
    ]) {
      expect(File('assets/poses/$slug.jpg').existsSync(), isTrue, reason: slug);
    }
    final total = Directory('assets')
        .listSync(recursive: true)
        .whereType<File>()
        .fold<int>(0, (sum, f) => sum + f.lengthSync());
    expect(total, lessThan(60 * 1024 * 1024));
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
    // 拍攝畫面會先查相機權限（#26），未允許時導向權限說明頁。
    (services.cameraPermission as FakeCameraPermissionGateway).currentStatus =
        CameraPermissionStatus.granted;
    await pumpDetail(tester, 'other-skateboard');

    await tester.tap(find.byKey(PoseDetailKeys.capture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(find.text('滑板腋下 · 腳架模式'), findsOneWidget);
  });

  testWidgets('320 個姿勢都能開啟詳情並顯示姿勢名', (tester) async {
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
