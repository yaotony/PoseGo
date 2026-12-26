import 'package:flutter/foundation.dart' show LicenseEntry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/core/about/about_info.dart';
import 'package:posego/core/accessibility/accessibility_settings.dart';
import 'package:posego/core/accessibility/capture_feedback.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/consent/consent_store.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/core/licenses/third_party_licenses.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/features/capture/capture_consent_screen.dart';
import 'package:posego/features/capture/live_pose_overlay.dart';
import 'package:posego/features/me/me_screen.dart';
import 'package:posego/features/me/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';
import 'helpers/pose_fakes.dart';

void main() {
  late GoRouter router;
  late InMemoryConsentStore consent;
  late InMemoryAccessibilityStore a11yStore;
  late AppServices services;
  late ControllablePoseEstimator estimator;
  late List<Uri> openedUrls;
  var urlResult = true;

  final fixedNow = DateTime(2026, 12, 25, 10);

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'PoseGo',
      packageName: 'tw.posego.app',
      version: '1.2.3',
      buildNumber: '45',
      buildSignature: '',
    );
    router = createAppRouter(initialLocation: Routes.settings);
    // 多數測試從「已在同意畫面同意」開始；全新安裝的情況在各測試自己建立。
    consent = InMemoryConsentStore(clock: () => fixedNow)
      ..setGranted(
        ConsentPurpose.onDeviceLiveCoach,
        true,
        source: ConsentSource.prompt,
      );
    a11yStore = InMemoryAccessibilityStore();
    estimator = ControllablePoseEstimator();
    openedUrls = [];
    urlResult = true;
    services = _buildServices(
      consent: consent,
      a11yStore: a11yStore,
      estimator: estimator,
      openUrl: (url) async {
        openedUrls.add(url);
        return urlResult;
      },
    );
  });
  tearDown(() => router.dispose());

  Future<void> pumpApp(WidgetTester tester, {AppServices? override}) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(services: override ?? services, router: router),
    );
    await tester.pumpAndSettle();
  }

  /// ListView 只建立看得到的項目，先捲到目標出現。
  Future<void> reveal(WidgetTester tester, Key key) async {
    await tester.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // 目標可能落在底部浮動分頁列後面（內容延伸到它後面），捲到畫面中央。
    await Scrollable.ensureVisible(
      tester.element(find.byKey(key)),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await reveal(tester, key);
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  group('同意', () {
    testWidgets('全新安裝：三項同意都預設關閉，且尚無紀錄', (tester) async {
      final fresh = InMemoryConsentStore(clock: () => fixedNow);
      await pumpApp(
        tester,
        override: _buildServices(
          consent: fresh,
          a11yStore: a11yStore,
          estimator: estimator,
        ),
      );
      expect(fresh.isGranted(ConsentPurpose.onDeviceLiveCoach), isFalse);
      expect(fresh.isGranted(ConsentPurpose.cloudPhotoAnalysis), isFalse);
      expect(fresh.recordOf(ConsentPurpose.onDeviceLiveCoach), isNull);
      expect(find.text('尚未做過選擇，目前是預設值。'), findsNWidgets(3));
    });

    testWidgets('撤回與重新同意：立即生效並記錄時間與政策版本', (tester) async {
      await pumpApp(tester);

      await tapKey(tester, MeScreenKeys.liveCoach);
      expect(services.liveCoach.enabled.value, isFalse);
      final withdrawn = consent.recordOf(ConsentPurpose.onDeviceLiveCoach)!;
      expect(withdrawn.granted, isFalse);
      expect(withdrawn.recordedAt, fixedNow);
      expect(withdrawn.policyVersion, consentPolicyVersion);
      expect(
        find.text('已於 2026/12/25 撤回（政策版本 $consentPolicyVersion）'),
        findsOneWidget,
      );

      await tapKey(tester, MeScreenKeys.liveCoach);
      expect(services.liveCoach.enabled.value, isTrue);
      expect(
        find.text('已於 2026/12/25 同意（政策版本 $consentPolicyVersion）'),
        findsOneWidget,
      );
    });

    testWidgets('雲端照片分析只記錄選擇，不影響裝置端辨識', (tester) async {
      await pumpApp(tester);
      await tapKey(tester, MeScreenKeys.cloudAnalysis);
      expect(consent.isGranted(ConsentPurpose.cloudPhotoAnalysis), isTrue);
      expect(services.liveCoach.enabled.value, isTrue);

      await tapKey(tester, MeScreenKeys.cloudAnalysis);
      expect(consent.isGranted(ConsentPurpose.cloudPhotoAnalysis), isFalse);
      expect(
        consent.recordOf(ConsentPurpose.cloudPhotoAnalysis)!.granted,
        isFalse,
      );
    });

    testWidgets('撤回後進拍攝畫面不啟動 PoseEstimator，重新同意後才啟動', (tester) async {
      await pumpApp(tester);
      await tapKey(tester, MeScreenKeys.liveCoach);

      // 撤回後再進拍攝畫面會先詢問；按「不同意」才進拍攝畫面，且不啟動辨識。
      router.go(Routes.captureSession);
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.captureConsent), findsOneWidget);
      expect(estimator.startCalls, 0);
      await tester.tap(find.byKey(ConsentKeys.decline));
      await tester.pumpAndSettle();
      expect(estimator.startCalls, 0);
      expect(find.byKey(LivePoseOverlayKeys.offHint), findsOneWidget);

      // 回到「我的」重新同意，再進拍攝畫面才會啟動。
      router.go(Routes.settings);
      await tester.pumpAndSettle();
      await tapKey(tester, MeScreenKeys.liveCoach);
      router.go(Routes.captureSession);
      await tester.pumpAndSettle();
      expect(estimator.startCalls, 1);
      expect(estimator.isRunning, isTrue);
      expect(find.byKey(LivePoseOverlayKeys.offHint), findsNothing);

      router.go(Routes.settings);
      await tester.pumpAndSettle();
    });

    testWidgets('在拍攝畫面運作中撤回，辨識立即停止', (tester) async {
      router.go(Routes.captureSession);
      await pumpApp(tester);
      expect(estimator.isRunning, isTrue);

      services.liveCoach.setEnabled(false);
      await tester.pump();
      expect(estimator.isRunning, isFalse);

      router.go(Routes.settings);
      await tester.pumpAndSettle();
    });

    testWidgets('重開 App（同一份本機儲存）仍是撤回狀態', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final first = SharedPrefsConsentStore(prefs, clock: () => fixedNow);
      first.setGranted(ConsentPurpose.onDeviceLiveCoach, false);
      first.setGranted(ConsentPurpose.cloudPhotoAnalysis, true);

      final reopened = SharedPrefsConsentStore(prefs);
      expect(reopened.isGranted(ConsentPurpose.onDeviceLiveCoach), isFalse);
      expect(reopened.isGranted(ConsentPurpose.cloudPhotoAnalysis), isTrue);
      final record = reopened.recordOf(ConsentPurpose.onDeviceLiveCoach)!;
      expect(record.recordedAt.toUtc(), fixedNow.toUtc());
      expect(record.policyVersion, consentPolicyVersion);

      await pumpApp(
        tester,
        override: _buildServices(
          consent: reopened,
          a11yStore: a11yStore,
          estimator: estimator,
        ),
      );
      final tile = tester.widget<SwitchListTile>(
        find.byKey(MeScreenKeys.liveCoach),
      );
      expect(tile.value, isFalse);
    });

    test('舊政策版本的「同意」失效，回到預設；「撤回」仍有效', () {
      const old = '2000-01-01';
      final store = InMemoryConsentStore(
        records: [
          ConsentRecord(
            purpose: ConsentPurpose.cloudPhotoAnalysis,
            granted: true,
            policyVersion: old,
            recordedAt: fixedNow,
          ),
          ConsentRecord(
            purpose: ConsentPurpose.onDeviceLiveCoach,
            granted: false,
            policyVersion: old,
            recordedAt: fixedNow,
          ),
        ],
      );
      expect(store.isGranted(ConsentPurpose.cloudPhotoAnalysis), isFalse);
      expect(store.isGranted(ConsentPurpose.onDeviceLiveCoach), isFalse);
    });

    test('損毀的本機紀錄視為沒有紀錄', () async {
      SharedPreferences.setMockInitialValues({
        SharedPrefsConsentStore.keyFor(ConsentPurpose.onDeviceLiveCoach): '{壞掉',
      });
      final store = SharedPrefsConsentStore(
        await SharedPreferences.getInstance(),
      );
      expect(store.recordOf(ConsentPurpose.onDeviceLiveCoach), isNull);
      expect(store.isGranted(ConsentPurpose.onDeviceLiveCoach), isFalse);
    });
  });

  group('無障礙', () {
    testWidgets('三個開關預設：語音開、觸覺開、大字關；切換立即生效並存檔', (tester) async {
      await pumpApp(tester);
      final a11y = services.accessibility;
      expect(a11y.voiceGuidance, isTrue);
      expect(a11y.haptics, isTrue);
      expect(a11y.largeText, isFalse);

      await tapKey(tester, MeScreenKeys.voice);
      await tapKey(tester, MeScreenKeys.haptics);
      await tapKey(tester, MeScreenKeys.largeText);
      expect(a11y.voiceGuidance, isFalse);
      expect(a11y.haptics, isFalse);
      expect(a11y.largeText, isTrue);
      expect(
        a11yStore.load(),
        const AccessibilityValues(
          voiceGuidance: false,
          haptics: false,
          largeText: true,
        ),
      );
    });

    testWidgets('大字模式以 MediaQuery textScaler 立即套用到整個 App', (tester) async {
      await pumpApp(tester);
      double scale() {
        final context = tester.element(find.byType(SettingsScreen));
        return MediaQuery.of(context).textScaler.scale(10) / 10;
      }

      expect(scale(), closeTo(1.0, 1e-9));
      await tapKey(tester, MeScreenKeys.largeText);
      expect(scale(), closeTo(AccessibilitySettings.largeTextFactor, 1e-9));
      expect(tester.takeException(), isNull);

      await tapKey(tester, MeScreenKeys.largeText);
      expect(scale(), closeTo(1.0, 1e-9));
    });

    testWidgets('大字模式下我的頁與底部分頁都不溢位', (tester) async {
      services.accessibility.setLargeText(true);
      await pumpApp(tester);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    test('設定存進 shared_preferences，重開後還在', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      AccessibilitySettings(store: SharedPrefsAccessibilityStore(prefs))
        ..setVoiceGuidance(false)
        ..setLargeText(true);

      final reopened = AccessibilitySettings(
        store: SharedPrefsAccessibilityStore(prefs),
      );
      expect(reopened.voiceGuidance, isFalse);
      expect(reopened.haptics, isTrue);
      expect(reopened.largeText, isTrue);
    });

    test('關閉觸覺與語音後 CaptureFeedback 不再發出；開啟後立即恢復', () async {
      final haptics = <HapticKind>[];
      final spoken = <String>[];
      final settings = AccessibilitySettings();
      final feedback = CaptureFeedback(
        settings: settings,
        speaker: _RecordingSpeaker(spoken),
        haptic: (kind) async => haptics.add(kind),
      );

      await feedback.haptic(HapticKind.shutter);
      await feedback.speak('往左一點');
      expect(haptics, [HapticKind.shutter]);
      expect(spoken, ['往左一點']);

      settings
        ..setHaptics(false)
        ..setVoiceGuidance(false);
      await feedback.haptic(HapticKind.tick);
      await feedback.speak('往右一點');
      expect(haptics, [HapticKind.shutter]);
      expect(spoken, ['往左一點']);

      settings.setHaptics(true);
      await feedback.haptic(HapticKind.achieved);
      expect(haptics, [HapticKind.shutter, HapticKind.achieved]);
      expect(spoken, hasLength(1));
    });
  });

  group('關於', () {
    testWidgets('顯示 package_info 的版本與組建編號', (tester) async {
      await pumpApp(tester);
      router.push(Routes.about);
      await tester.pumpAndSettle();
      await reveal(tester, MeScreenKeys.version);
      expect(find.text('1.2.3 (45)'), findsOneWidget);
    });

    testWidgets('隱私政策連結開啟設定的網址；失敗時提示', (tester) async {
      await pumpApp(tester);
      router.push(Routes.about);
      await tester.pumpAndSettle();
      await tapKey(tester, MeScreenKeys.privacyPolicy);
      expect(openedUrls, [Uri.parse(privacyPolicyUrl)]);
      expect(privacyPolicyUrl, startsWith('https://'));
      expect(find.text('無法開啟連結，請稍後再試。'), findsNothing);

      urlResult = false;
      await tapKey(tester, MeScreenKeys.privacyPolicy);
      expect(find.text('無法開啟連結，請稍後再試。'), findsOneWidget);
    });

    testWidgets('開放原始碼授權開啟授權頁', (tester) async {
      await pumpApp(tester);
      router.push(Routes.about);
      await tester.pumpAndSettle();
      await tapKey(tester, MeScreenKeys.licenses);
      expect(find.byType(LicensePage), findsOneWidget);
    });

    testWidgets('AI 與授權說明列出模型授權與 MediaPipe 使用量統計及關閉方式', (tester) async {
      await pumpApp(tester);
      router.push(Routes.about);
      await tester.pumpAndSettle();
      await tapKey(tester, MeScreenKeys.aiNotice);

      final body = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .firstWhere((text) => text.contains('Pose Landmarker'));
      expect(body, contains('Apache License 2.0'));
      expect(body, contains('使用量統計'));
      expect(body, contains('關閉即時姿勢教練'));
      expect(find.byKey(MeScreenKeys.aiNoticeLicenses), findsOneWidget);

      await tapKey(tester, MeScreenKeys.aiNoticeLicenses);
      expect(find.byType(LicensePage), findsOneWidget);
    });

    test('授權頁收錄 MediaPipe NOTICE（含隱私聲明）、OpenCV notices 與模型授權', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final entries = await ThirdPartyNotices.entries(rootBundle).toList();
      expect(entries, hasLength(3));
      String text(LicenseEntry entry) =>
          entry.paragraphs.map((p) => p.text).join('\n');

      expect(entries[0].packages, ThirdPartyNotices.mediaPipePackages);
      expect(text(entries[0]), contains('MediaPipe Tasks Privacy Notice'));
      expect(text(entries[0]), contains('metrics'));
      expect(entries[1].packages, ThirdPartyNotices.mediaPipePackages);
      expect(entries[2].packages, ThirdPartyNotices.poseModelPackages);
      expect(text(entries[2]), contains('Apache License'));
    });
  });
}

AppServices _buildServices({
  required ConsentStore consent,
  required AccessibilityStore a11yStore,
  required PoseEstimator estimator,
  UrlOpener? openUrl,
}) => AppServices(
  camera: RecordingCameraService(photoPath: '/tmp/p.jpg'),
  poseEstimator: estimator,
  cameraPermission: FakeCameraPermissionGateway(
    currentStatus: CameraPermissionStatus.granted,
  ),
  consent: consent,
  accessibility: AccessibilitySettings(store: a11yStore),
  openUrl: openUrl,
);

class _RecordingSpeaker implements VoiceSpeaker {
  _RecordingSpeaker(this.spoken);

  final List<String> spoken;

  @override
  Future<void> speak(String text) async => spoken.add(text);
}
