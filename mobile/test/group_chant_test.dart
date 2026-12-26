import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/theme/posego_palette.dart';
import 'package:posego/core/accessibility/accessibility_settings.dart';
import 'package:posego/core/accessibility/capture_feedback.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/capture/group_chant.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/chant_widgets.dart';
import 'package:posego/features/me/settings_screen.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_copy.dart';
import 'package:posego/shared/poses/pose_photo.dart';
import 'package:posego/shared/poses/pose_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/capture_settings.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

class _RecordingSpeaker implements VoiceSpeaker {
  final all = <String>[];

  /// 口號問句（不含倒數數字）。
  List<String> get spoken => all.where((t) => int.tryParse(t) == null).toList();

  /// 倒數數字。
  List<String> get ticks => all.where((t) => int.tryParse(t) != null).toList();

  @override
  Future<void> speak(String text) async => all.add(text);
}

/// 2 人的測試姿勢（#101 的多人姿勢進 catalog 前，用注入的姿勢來源測）。
const _duo = Pose(
  slug: 'test-duo',
  scene: PoseScene.beach,
  gender: PoseGender.female,
  difficulty: PoseDifficulty.beginner,
  framing: PoseFraming.full,
  style: PoseStyle.romantic,
  cameraAngle: CameraAngle.eyeLevel,
  tone: StickerTone.yellow,
  people: 2,
  copy: PoseCopy(
    name: '雙人合照',
    body: PoseBodyCopy.empty,
    camera: '',
    framing: '',
    safety: '',
  ),
);

void main() {
  late GoRouter router;
  late PhotoCameraService camera;
  late _RecordingSpeaker speaker;
  late InMemoryChantSettingsStore chantStore;
  late ChantSettings chantSettings;
  late PoseSourceController source;
  late List<GroupChant> allChants;

  // 真的讀 assets/chants/chants.json（FakeAsync 推不動檔案 IO，所以在這裡先讀好）。
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    allChants = await GroupChantStore().load();
  });

  setUp(() {
    camera = PhotoCameraService();
    speaker = _RecordingSpeaker();
    chantStore = InMemoryChantSettingsStore();
    chantSettings = ChantSettings(store: chantStore);
    source = PoseSourceController(local: [_duo, ...PoseCatalog.all]);
    router = createAppRouter(initialLocation: Routes.captureSessionFor(null));
  });

  tearDown(() {
    router.dispose();
    source.dispose();
  });

  Future<void> pumpSession(
    WidgetTester tester, {
    String? poseId = 'test-duo',
  }) async {
    useZhTwPhone(tester);
    router.dispose();
    router = createAppRouter(initialLocation: Routes.captureSessionFor(poseId));
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(
          gateway: FakeCameraPermissionGateway(
            currentStatus: CameraPermissionStatus.granted,
          ),
          camera: camera,
          chantSettings: chantSettings,
          groupChants: GroupChantStore.fixed(allChants),
          voiceSpeaker: speaker,
        ),
        router: router,
        poseSource: source,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(ChantKeys.chip));
    await tester.pumpAndSettle();
  }

  Finder inOverlay(String text) => find.descendant(
    of: find.byKey(ChantKeys.overlay),
    matching: find.textContaining(text),
  );

  group('清單', () {
    test('載入至少 12 則，欄位與分組正確', () async {
      final chants = allChants;
      expect(chants.length, greaterThanOrEqualTo(12));
      expect({for (final c in chants) c.id}.length, chants.length);

      final watermelon = chants.firstWhere((c) => c.id == 'watermelon');
      expect(watermelon.prompt, '西瓜甜不甜？');
      expect(watermelon.answer, '甜！');
      expect(watermelon.tags, {'classic'});

      final heart = chants.firstWhere((c) => c.id == 'heart');
      expect(heart.gestureId, 'gesture-finger-heart');
      expect(heart.isGesture, isTrue);
      expect(heart.answerText, '比心');

      final year = chants.firstWhere((c) => c.id == 'year2026');
      expect(year.gestureId, 'gesture-number-2026');
      // 口號的 gestureId 一定指到手勢場景的姿勢（#103）。
      for (final c in chants.where((c) => c.gestureId != null)) {
        final gesture = PoseCatalog.byId(c.gestureId);
        expect(gesture, isNotNull, reason: '${c.id} 的 gestureId 不在目錄');
        expect(gesture!.scene, PoseScene.gesture, reason: c.id);
      }

      final groups = GroupChantStore.grouped(chants);
      expect(groups.keys.toList(), [
        for (final t in chantTagOrder)
          if (groups.containsKey(t)) t,
      ]);
      expect(groups.keys, containsAll(['classic', 'seasonal', 'gesture']));
      expect(groups.values.expand((l) => l).length, chants.length);
      expect(groups['classic']!.map((c) => c.id), contains('watermelon'));
      expect(groups['seasonal']!.map((c) => c.id), contains('graduation'));
      expect(groups['gesture']!.map((c) => c.id), contains('heart'));
      for (final tags in chants.map((c) => c.tags)) {
        expect(chantTagOrder, containsAll(tags));
      }
    });

    test('ChantSettings 預設值與持久化', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = ChantSettings(store: SharedPrefsChantSettingsStore(prefs));
      expect(a.enabled, isTrue);
      expect(a.showForSolo, isFalse);
      expect(a.selectedId, isNull);
      a.setEnabled(false);
      a.setShowForSolo(true);
      a.select('cheese');
      final b = ChantSettings(store: SharedPrefsChantSettingsStore(prefs));
      expect(b.enabled, isFalse);
      expect(b.showForSolo, isTrue);
      expect(b.selectedId, 'cheese');
      b.select(null);
      expect(
        ChantSettings(store: SharedPrefsChantSettingsStore(prefs)).selectedId,
        isNull,
      );
    });
  });

  group('拍攝畫面', () {
    testWidgets('多人姿勢顯示 chip，面板選定後名牌下方顯示並持久化', (tester) async {
      await pumpSession(tester);
      expect(find.byKey(ChantKeys.chip), findsOneWidget);
      expect(find.text('口號：隨機'), findsOneWidget);

      await openSheet(tester);
      expect(find.byKey(ChantKeys.sheet), findsOneWidget);
      expect(find.byKey(ChantKeys.random), findsOneWidget);
      expect(find.text('經典'), findsOneWidget);
      expect(find.byKey(ChantKeys.option('cheese')), findsOneWidget);

      await tester.tap(find.byKey(ChantKeys.option('watermelon')));
      await tester.pumpAndSettle();
      expect(find.byKey(ChantKeys.sheet), findsNothing);
      expect(find.text('口號：西瓜甜不甜？'), findsOneWidget);
      expect(find.byKey(ChantKeys.hint), findsOneWidget);
      expect(find.text('口號：西瓜甜不甜？→ 甜！'), findsOneWidget);
      expect(chantStore.selectedId, 'watermelon');
    });

    testWidgets('面板可搜尋，也可改回隨機', (tester) async {
      chantSettings.select('cheese');
      await pumpSession(tester);
      expect(find.text('口號：Say cheese！'), findsOneWidget);

      await openSheet(tester);
      await tester.enterText(find.byKey(ChantKeys.search), '茄子');
      await tester.pump();
      expect(find.byKey(ChantKeys.option('eggplant')), findsOneWidget);
      expect(find.byKey(ChantKeys.option('cheese')), findsNothing);
      await tester.enterText(find.byKey(ChantKeys.search), '');
      await tester.pump();

      await tester.tap(find.byKey(ChantKeys.random));
      await tester.pumpAndSettle();
      expect(chantStore.selectedId, isNull);
      expect(find.text('口號：隨機'), findsOneWidget);
    });

    testWidgets('倒數 5 秒：剩 2 秒念問句恰好一次，字幕出現', (tester) async {
      chantSettings.select('watermelon');
      await pumpSession(tester);

      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pump();
      expect(speaker.spoken, isEmpty);
      expect(inOverlay('西瓜甜不甜？'), findsOneWidget);
      expect(inOverlay('大家一起喊：甜！'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2)); // 剩 3
      expect(speaker.spoken, isEmpty);
      expect(speaker.ticks, ['3']);
      await tester.pump(const Duration(seconds: 1)); // 剩 2
      expect(speaker.spoken, ['西瓜甜不甜？']);
      await tester.pump(const Duration(seconds: 1)); // 剩 1
      expect(speaker.spoken, ['西瓜甜不甜？']);
      // 問句念出後不再念數字，避免截斷問句。
      expect(speaker.ticks, ['3']);

      await tester.pump(const Duration(seconds: 1)); // 剩 0，拍照
      await tester.pumpAndSettle();
      expect(speaker.spoken, ['西瓜甜不甜？']);
      expect(camera.captureCalls, 1);
    });

    testWidgets('語音提示關閉：不出聲，字幕照顯示', (tester) async {
      chantSettings.select('watermelon');
      final accessibility = AccessibilitySettings()..setVoiceGuidance(false);
      useZhTwPhone(tester);
      await tester.pumpWidget(
        PoseGoApp(
          services: fakeServices(
            gateway: FakeCameraPermissionGateway(
              currentStatus: CameraPermissionStatus.granted,
            ),
            camera: camera,
            chantSettings: chantSettings,
            groupChants: GroupChantStore.fixed(allChants),
            voiceSpeaker: speaker,
            accessibility: accessibility,
          ),
          router: router..go(Routes.captureSessionFor('test-duo')),
          poseSource: source,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pump(const Duration(seconds: 3));
      expect(speaker.spoken, isEmpty);
      expect(inOverlay('西瓜甜不甜？'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    });

    testWidgets('動作型口號：字幕寫「大家一起：比心」', (tester) async {
      chantSettings.select('heart');
      await pumpSession(tester);
      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pump();
      expect(inOverlay('大家一起：比心'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('口號有搭配手勢：倒數大字下方顯示手勢縮圖（#103）', (tester) async {
      chantSettings.select('heart');
      await pumpSession(tester);
      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pump();

      final thumb = find.byKey(ChantKeys.gestureThumb);
      expect(thumb, findsOneWidget);
      // 縮圖在口號字幕卡片裡，用的是該手勢的 1x 縮圖。
      expect(
        find.descendant(of: find.byKey(ChantKeys.overlay), matching: thumb),
        findsOneWidget,
      );
      final photo = tester.widget<PosePhoto>(
        find.descendant(of: thumb, matching: find.byType(PosePhoto)),
      );
      expect(photo.pose.slug, 'gesture-finger-heart');
      expect(photo.pose.imageAsset, 'assets/poses/gesture-finger-heart.jpg');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('口號沒有搭配手勢：不顯示縮圖', (tester) async {
      chantSettings.select('watermelon');
      await pumpSession(tester);
      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pump();
      expect(find.byKey(ChantKeys.overlay), findsOneWidget);
      expect(find.byKey(ChantKeys.gestureThumb), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('隨機模式：倒數開始時抽一則，固定到拍完', (tester) async {
      await pumpSession(tester);
      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pump();

      final caption = find.descendant(
        of: find.byKey(ChantKeys.overlay),
        matching: find.byType(Text),
      );
      final first = tester.widgetList<Text>(caption).first.data!;
      expect(first, isNotEmpty);
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
        expect(tester.widgetList<Text>(caption).first.data, first);
      }
      await tester.pump(const Duration(seconds: 1)); // 剩 1
      expect(speaker.spoken, [first]);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(speaker.spoken, [first]);
    });

    testWidgets('倒數設「關」：不喊，名牌下方仍顯示口號', (tester) async {
      chantSettings.select('watermelon');
      await pumpSession(tester);
      await timerOff(tester);

      expect(find.text('口號：西瓜甜不甜？→ 甜！'), findsOneWidget);
      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pumpAndSettle();
      expect(camera.captureCalls, 1);
      expect(speaker.spoken, isEmpty);
    });

    testWidgets('單人姿勢不顯示；單人也顯示開啟後才顯示', (tester) async {
      await pumpSession(tester, poseId: null);
      expect(find.byKey(ChantKeys.chip), findsNothing);
      expect(find.byKey(ChantKeys.hint), findsNothing);

      chantSettings.setShowForSolo(true);
      await tester.pumpAndSettle();
      expect(find.byKey(ChantKeys.chip), findsOneWidget);
      expect(find.byKey(ChantKeys.hint), findsOneWidget);
    });

    testWidgets('設定關閉後多人姿勢也不顯示，倒數不念', (tester) async {
      chantSettings.setEnabled(false);
      await pumpSession(tester);
      expect(find.byKey(ChantKeys.chip), findsNothing);
      expect(find.byKey(ChantKeys.hint), findsNothing);

      await tester.tap(find.byKey(CaptureControlKeys.shutter));
      await tester.pump();
      expect(find.byKey(ChantKeys.overlay), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(speaker.spoken, isEmpty);
    });
  });

  testWidgets('設定頁的「團體口號」與「單人也顯示」開關寫入設定', (tester) async {
    useZhTwPhone(tester);
    router.dispose();
    router = createAppRouter(initialLocation: Routes.settings);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(chantSettings: chantSettings),
        router: router,
        poseSource: source,
      ),
    );
    await tester.pumpAndSettle();

    Future<void> reveal(Key key) async {
      await tester.scrollUntilVisible(
        find.byKey(key),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
    }

    await reveal(SettingsKeys.chantSolo);
    expect(
      tester.widget<SwitchListTile>(find.byKey(SettingsKeys.chant)).value,
      isTrue,
    );
    await tester.tap(find.byKey(SettingsKeys.chantSolo));
    await tester.pumpAndSettle();
    expect(chantStore.showForSolo, isTrue);

    await reveal(SettingsKeys.chant);
    await tester.tap(find.byKey(SettingsKeys.chant));
    await tester.pumpAndSettle();
    expect(chantStore.enabled, isFalse);
  });
}
