import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/l10n/app_localizations.dart';
import 'package:posego/l10n/app_localizations_zh.dart';
import 'package:posego/core/membership/membership_policy.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_gestures.dart';
import 'package:posego/shared/poses/pose_landmarks.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_copy.dart';
import 'package:posego/shared/poses/pose_photo.dart';
import 'package:posego/shared/poses/pose_sticker.dart';

import 'helpers/fake_store_client.dart';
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
    // 關鍵點是真的檔案 I/O，widget 測試的假非同步環境裡不會完成，先用 runAsync 載好（#81）。
    await tester.runAsync(() => PoseDetailScreen.landmarksStore.load());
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
    // 有關鍵點（#81）：示範照疊骨架、五個部位局部放大、構圖疊圖；通用火柴人不顯示。
    // 上面的迴圈已捲到最下面，清單是惰性建構，先捲回身體段落。
    await tester.scrollUntilVisible(find.byKey(PoseDetailKeys.body), -300);
    expect(find.byKey(PoseDetailKeys.landmarkOverlay), findsOneWidget);
    expect(find.byKey(PoseDetailKeys.skeleton), findsNothing);
    for (final part in BodyPart.values) {
      expect(
        find.byKey(PoseDetailKeys.zoom(part)),
        findsOneWidget,
        reason: part.name,
      );
    }
    await tester.scrollUntilVisible(
      find.byKey(PoseDetailKeys.framingOverlay),
      200,
    );
    expect(find.byKey(PoseDetailKeys.framingOverlay), findsOneWidget);
    expect(find.textContaining('虛線：建議的畫面下緣'), findsOneWidget);
    expect(find.textContaining('相機：'), findsOneWidget);
    expect(find.textContaining('雙臂往斜上方伸直'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(PoseDetailKeys.safety), 300);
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

  test('已同步的示範照 1x 與 3.0x 成對且已壓縮；最早 32 式都在；mobile/assets 不超過 80 MB', () {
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
    expect(total, lessThan(80 * 1024 * 1024));
  });

  testWidgets('「用這個姿勢拍」不經教學，直接進拍攝畫面並帶入姿勢名（#79）', (tester) async {
    (services.cameraPermission as FakeCameraPermissionGateway).currentStatus =
        CameraPermissionStatus.granted;
    await pumpDetail(tester, 'garden-twirl');

    await tester.tap(find.byKey(PoseDetailKeys.capture));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.captureOnboarding), findsNothing);
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(find.text('花園轉圈 · 腳架模式'), findsOneWidget);
    expect(find.byKey(CaptureSessionKeys.poseLabel), findsOneWidget);
  });

  testWidgets('未允許相機時，「用這個姿勢拍」先到權限說明頁，不經教學', (tester) async {
    await pumpDetail(tester, 'other-skateboard');

    await tester.tap(find.byKey(PoseDetailKeys.capture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureOnboarding), findsNothing);
    expect(find.byKey(ScreenKeys.cameraPermission), findsOneWidget);

    // 拍攝畫面會先查相機權限（#26），允許後再進來就是拍攝畫面。
    (services.cameraPermission as FakeCameraPermissionGateway).currentStatus =
        CameraPermissionStatus.granted;
    router.go(Routes.poseDetail('other-skateboard'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(PoseDetailKeys.capture));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(find.text('滑板腋下 · 腳架模式'), findsOneWidget);
  });

  testWidgets('416 個姿勢都能開啟詳情並顯示姿勢名', (tester) async {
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

  testWidgets('讀不到關鍵點時退回通用火柴人與純文字，構圖疊圖不顯示', (tester) async {
    PoseDetailScreen.landmarksStore = PoseLandmarksStore(
      bundle: _EmptyBundle(),
    );
    addTearDown(() => PoseDetailScreen.landmarksStore = PoseLandmarksStore());
    await pumpDetail(tester, 'wall-arms-up');
    expect(find.byKey(PoseDetailKeys.skeleton), findsOneWidget);
    expect(find.byKey(PoseDetailKeys.landmarkOverlay), findsNothing);
    expect(find.byKey(PoseDetailKeys.framingOverlay), findsNothing);
    expect(find.textContaining('雙臂往斜上方伸直'), findsOneWidget);
  });

  test('landmarks.json 涵蓋所有已同步示範照，每張 33 點且座標合理', () {
    final raw = jsonDecode(
      File('assets/poses/landmarks.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final pose in PoseCatalog.all) {
      if (!File(pose.imageAsset).existsSync()) continue;
      expect(raw.containsKey(pose.slug), isTrue, reason: pose.slug);
    }
    for (final MapEntry(key: slug, value: pts) in raw.entries) {
      final lm = PoseLandmarks.fromJson(pts as List<dynamic>);
      expect(lm.points.length, 33, reason: slug);
      expect(lm.visibility[PoseLandmarks.nose], greaterThan(0.3), reason: slug);
      final head = lm.regionOf(BodyPart.head);
      expect(head, isNotNull, reason: slug);
      expect(head!.width, greaterThan(0.05), reason: slug);
    }
  });

  group('可搭配手勢（#103）', () {
    List<String> shownGestures(WidgetTester tester) => [
      for (final g in PoseCatalog.all.where((p) => p.isGesture))
        if (find.byKey(PoseDetailKeys.gesture(g.slug)).evaluate().isNotEmpty)
          g.slug,
    ];

    /// 捲到貼紙出現後觸發它的 onTap：貼紙可能落在底部「用這個姿勢拍」列下方，
    /// 直接點座標會點到那一列，所以呼叫 onTap（路由與閘門邏輯照常執行）。
    Future<void> tapSticker(WidgetTester tester, Finder sticker) async {
      await tester.scrollUntilVisible(
        sticker,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      tester.widget<PoseSticker>(sticker).onTap();
      await tester.pumpAndSettle();
    }

    testWidgets('2 人姿勢在「身體怎麼擺」下方顯示 3 張手勢貼紙，人數相同的優先', (tester) async {
      await pumpDetail(tester, 'beach-duo-heart-hands');
      final pose = PoseCatalog.byId('beach-duo-heart-hands')!;
      final expected = PoseGestures.suggestionsFor(pose);
      expect(expected, hasLength(3));
      expect(expected.every((g) => g.people == 2), isTrue);

      final section = find.byKey(PoseDetailKeys.gestures);
      await tester.scrollUntilVisible(
        section,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('GESTURE · 可搭配手勢'), findsOneWidget);
      expect(
        shownGestures(tester).toSet(),
        expected.map((g) => g.slug).toSet(),
      );
      expect(
        tester.getTopLeft(section).dy,
        greaterThan(tester.getTopLeft(find.byKey(PoseDetailKeys.body)).dy),
      );
      // 推薦列在身體段落與相機段落之間。
      await tester.scrollUntilVisible(
        find.byKey(PoseDetailKeys.camera),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.getTopLeft(find.byKey(PoseDetailKeys.camera)).dy,
        greaterThan(tester.getBottomLeft(section).dy),
      );
    });

    testWidgets('3 人以上姿勢推薦 3 人以上的手勢', (tester) async {
      await pumpDetail(tester, 'beach-group-picnic-cheers');
      final expected = PoseGestures.suggestionsFor(
        PoseCatalog.byId('beach-group-picnic-cheers')!,
      );
      expect(expected, hasLength(3));
      expect(expected.every((g) => g.people >= 3), isTrue);
      await tester.scrollUntilVisible(
        find.byKey(PoseDetailKeys.gestures),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(shownGestures(tester).toSet(), {for (final g in expected) g.slug});
    });

    testWidgets('點手勢貼紙進到該手勢的詳情頁', (tester) async {
      await pumpDetail(tester, 'beach-duo-heart-hands');
      final first = PoseGestures.suggestionsFor(
        PoseCatalog.byId('beach-duo-heart-hands')!,
      ).first;
      final sticker = find.byKey(PoseDetailKeys.gesture(first.slug));
      await tapSticker(tester, sticker);
      expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
      final name = PoseCopy.of(AppLocalizationsZh(), first.slug).name;
      expect(tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data, name);
    });

    testWidgets('手勢本身與 1 人姿勢的詳情頁不顯示這一列', (tester) async {
      await pumpDetail(tester, 'gesture-peace');
      expect(find.byKey(PoseDetailKeys.gestures), findsNothing);
      await pumpDetail(tester, 'wall-arms-up');
      expect(find.byKey(PoseDetailKeys.gestures), findsNothing);
    });

    testWidgets('非會員點鎖住的手勢進訂閱頁', (tester) async {
      services = fakeServices(membership: freeMembershipGate());
      final gate = services.membership;
      // 找一個推薦裡含會員專屬手勢的多人姿勢。
      final pose = PoseCatalog.all.firstWhere(
        (p) =>
            p.people >= 2 &&
            !p.isGesture &&
            PoseGestures.suggestionsFor(p)
                .any((g) => !MembershipPolicy.isPoseUnlocked(g.slug, gate)),
      );
      final locked = PoseGestures.suggestionsFor(pose)
          .firstWhere((g) => !MembershipPolicy.isPoseUnlocked(g.slug, gate));
      await pumpDetail(tester, pose.slug);
      final sticker = find.byKey(PoseDetailKeys.gesture(locked.slug));
      await tapSticker(tester, sticker);
      expect(find.byKey(ScreenKeys.membership), findsOneWidget);
    });
  });

  test('PoseGestures.suggestionsFor：固定結果、不重複、不同姿勢推薦不同', () {
    final duo = PoseCatalog.byId('cafe-duo-sofa-book')!;
    final a = PoseGestures.suggestionsFor(duo);
    expect(
      PoseGestures.suggestionsFor(duo).map((g) => g.slug),
      a.map((g) => g.slug),
    );
    expect(a.map((g) => g.slug).toSet(), hasLength(3));
    expect(a.every((g) => g.isGesture), isTrue);
    final distinct = {
      for (final p in PoseCatalog.all.where(
        (p) => p.people == 2 && !p.isGesture,
      ))
        PoseGestures.suggestionsFor(p).map((g) => g.slug).join(','),
    };
    expect(distinct.length, greaterThan(10));
    // 1 人姿勢與手勢本身沒有推薦；同組不足 3 個時用另一組補滿。
    expect(
      PoseGestures.suggestionsFor(PoseCatalog.byId('wall-arms-up')!),
      isEmpty,
    );
    expect(
      PoseGestures.suggestionsFor(PoseCatalog.byId('gesture-peace')!),
      isEmpty,
    );
    final onlyTwo = PoseCatalog.all
        .where((p) => p.isGesture && p.people == 2)
        .take(2)
        .toList();
    final onlyThree = PoseCatalog.all
        .where((p) => p.isGesture && p.people == 3)
        .take(1)
        .toList();
    final filled = PoseGestures.suggestionsFor(
      duo,
      catalog: [...onlyThree, ...onlyTwo],
    );
    expect(filled, hasLength(3));
    expect(filled.take(2).every((g) => g.people == 2), isTrue);
  });

  testWidgets('找不到的姿勢顯示空狀態', (tester) async {
    await pumpDetail(tester, 'city-007');
    expect(find.byKey(PoseDetailKeys.notFound), findsOneWidget);
    expect(find.textContaining('city-007'), findsOneWidget);
    expect(find.byKey(PoseDetailKeys.capture), findsNothing);
  });
}

/// 讀不到任何資產的 bundle，用來驗證沒有關鍵點時的退回路徑。
class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      throw FlutterError('no asset: $key');
}
