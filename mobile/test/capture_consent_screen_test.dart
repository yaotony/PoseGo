import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/about/about_info.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/consent/consent_store.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/features/capture/capture_consent_screen.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/capture/live_pose_overlay.dart';
import 'package:posego/features/me/me_screen.dart';

import 'helpers/capture_settings.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';
import 'helpers/pose_fakes.dart';

void main() {
  late GoRouter router;
  late InMemoryConsentStore consent;
  late ControllablePoseEstimator estimator;
  late FakeCameraPermissionGateway gateway;
  late List<Uri> openedUrls;

  final fixedNow = DateTime(2026, 12, 25, 10);

  setUp(() {
    router = createAppRouter(initialLocation: Routes.captureSession);
    consent = InMemoryConsentStore(clock: () => fixedNow);
    estimator = ControllablePoseEstimator();
    gateway = FakeCameraPermissionGateway(
      currentStatus: CameraPermissionStatus.granted,
    );
    openedUrls = [];
  });
  tearDown(() => router.dispose());

  Future<void> pumpApp(WidgetTester tester) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(
        services: AppServices(
          camera: RecordingCameraService(photoPath: '/tmp/p.jpg'),
          poseEstimator: estimator,
          cameraPermission: gateway,
          consent: consent,
          openUrl: (url) async {
            openedUrls.add(url);
            return true;
          },
        ),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> leave(WidgetTester tester) async {
    router.go(Routes.me);
    await tester.pumpAndSettle();
  }

  testWidgets('沒有同意紀錄：拍攝畫面前先出現同意畫面，未同意不啟動辨識', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(ScreenKeys.captureConsent), findsOneWidget);
    expect(find.byKey(ScreenKeys.captureSession), findsNothing);
    expect(estimator.startCalls, 0);
    expect(find.text('要開啟裝置端姿勢辨識嗎？'), findsOneWidget);
    // 內容：不上傳、metrics 告知、關閉方式。
    expect(find.textContaining('不會上傳'), findsOneWidget);
    expect(find.textContaining('使用量統計'), findsWidgets);
    expect(find.textContaining('到「我的」開啟或撤回'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('同意畫面連到隱私政策', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, ConsentKeys.privacyPolicy);
    expect(openedUrls, [Uri.parse(privacyPolicyUrl)]);
    await leave(tester);
  });

  testWidgets('同意：寫入紀錄、進拍攝畫面並啟動辨識，之後不再詢問', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, ConsentKeys.agree);

    final record = consent.recordOf(ConsentPurpose.onDeviceLiveCoach)!;
    expect(record.granted, isTrue);
    expect(record.recordedAt, fixedNow);
    expect(record.policyVersion, consentPolicyVersion);
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(estimator.startCalls, 1);
    expect(estimator.isRunning, isTrue);
    expect(find.byKey(LivePoseOverlayKeys.offHint), findsNothing);

    // 離開再進來：不再出現同意畫面。
    await leave(tester);
    router.go(Routes.captureSession);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureConsent), findsNothing);
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    await leave(tester);
  });

  testWidgets('拒絕：寫入紀錄，只用手動拍攝並顯示「即時教練已關閉」，不再詢問', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, ConsentKeys.decline);

    final record = consent.recordOf(ConsentPurpose.onDeviceLiveCoach)!;
    expect(record.granted, isFalse);
    expect(record.recordedAt, fixedNow);
    expect(record.policyVersion, consentPolicyVersion);
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    expect(estimator.startCalls, 0);
    expect(find.byKey(LivePoseOverlayKeys.offHint), findsOneWidget);
    expect(find.text('即時教練已關閉'), findsOneWidget);
    expect(find.byKey(LivePoseOverlayKeys.skeleton), findsNothing);
    // 手動快門可用。
    await timerOff(tester);
    await tapKey(tester, CaptureSessionKeys.shutter);
    await declinePhotoLocation(tester);
    // 拍到照片後進入檢視連拍頁（#30）。
    expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);

    await leave(tester);
    router.go(Routes.captureSession);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureConsent), findsNothing);
    expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
    await leave(tester);
  });

  testWidgets('在「我的」撤回後再進拍攝畫面會再次詢問', (tester) async {
    consent.setGranted(
      ConsentPurpose.onDeviceLiveCoach,
      true,
      source: ConsentSource.prompt,
    );
    // 同意開關在設定頁（#94）。
    router = createAppRouter(initialLocation: Routes.settings);
    await pumpApp(tester);

    await tester.scrollUntilVisible(
      find.byKey(MeScreenKeys.liveCoach),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(MeScreenKeys.liveCoach));
    await tester.pumpAndSettle();
    await tapKey(tester, MeScreenKeys.liveCoach);
    expect(consent.isGranted(ConsentPurpose.onDeviceLiveCoach), isFalse);

    router.go(Routes.captureSession);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureConsent), findsOneWidget);
    expect(estimator.startCalls, 0);

    await tapKey(tester, ConsentKeys.agree);
    expect(consent.isGranted(ConsentPurpose.onDeviceLiveCoach), isTrue);
    expect(estimator.isRunning, isTrue);
    await leave(tester);
  });

  for (final granted in [true, false]) {
    testWidgets('政策版本更新後再詢問（舊紀錄為${granted ? '同意' : '拒絕'}）', (tester) async {
      consent = InMemoryConsentStore(
        records: [
          ConsentRecord(
            purpose: ConsentPurpose.onDeviceLiveCoach,
            granted: granted,
            policyVersion: '2000-01-01',
            recordedAt: fixedNow,
            source: ConsentSource.prompt,
          ),
        ],
        clock: () => fixedNow,
      );
      await pumpApp(tester);

      expect(find.byKey(ScreenKeys.captureConsent), findsOneWidget);
      expect(estimator.startCalls, 0);
      await tapKey(tester, ConsentKeys.agree);
      expect(
        consent.recordOf(ConsentPurpose.onDeviceLiveCoach)!.policyVersion,
        consentPolicyVersion,
      );
      expect(estimator.isRunning, isTrue);
      await leave(tester);
    });
  }

  testWidgets('相機權限未允許時先走權限流程，不會先出現同意畫面', (tester) async {
    gateway.currentStatus = CameraPermissionStatus.denied;
    await pumpApp(tester);
    expect(find.byKey(ScreenKeys.cameraPermission), findsOneWidget);
    expect(find.byKey(ScreenKeys.captureConsent), findsNothing);
    await leave(tester);
  });

  test('needsPrompt：沒有紀錄、版本過期、在「我的」撤回才需要詢問', () {
    const purpose = ConsentPurpose.onDeviceLiveCoach;
    final store = InMemoryConsentStore();
    expect(store.needsPrompt(purpose), isTrue);
    store.setGranted(purpose, true, source: ConsentSource.prompt);
    expect(store.needsPrompt(purpose), isFalse);
    store.setGranted(purpose, false);
    expect(store.needsPrompt(purpose), isTrue);
    store.setGranted(purpose, false, source: ConsentSource.prompt);
    expect(store.needsPrompt(purpose), isFalse);
  });

  test('舊版（#37）沒有 source 欄位的紀錄視為來自「我的」', () {
    final record = ConsentRecord.tryParse(
      ConsentPurpose.onDeviceLiveCoach,
      '{"granted":false,"policyVersion":"$consentPolicyVersion",'
      '"recordedAt":"2026-12-25T02:00:00.000Z"}',
    )!;
    expect(record.source, ConsentSource.settings);
    final store = InMemoryConsentStore(records: [record]);
    expect(store.needsPrompt(ConsentPurpose.onDeviceLiveCoach), isTrue);
  });
}
