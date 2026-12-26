import 'package:flutter/foundation.dart' show LicenseEntry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/core/licenses/third_party_licenses.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/features/me/me_screen.dart';
import 'package:posego/l10n/app_localizations.dart';
import 'package:posego/shared/poses/pose_source.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late AppServices services;

  Future<void> pumpMe(WidgetTester tester) async {
    useZhTwPhone(tester);
    services = AppServices(
      camera: RecordingCameraService(),
      poseEstimator: StubPoseEstimator(),
      cameraPermission: FakeCameraPermissionGateway(),
    );
    final poseSource = PoseSourceController();
    addTearDown(poseSource.dispose);
    await tester.pumpWidget(
      AppServicesScope(
        services: services,
        child: PoseSourceScope(
          controller: poseSource,
          child: const MaterialApp(
            supportedLocales: supportedAppLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: MeScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('可關閉與重新開啟即時姿勢教練', (tester) async {
    await pumpMe(tester);
    expect(find.text('即時姿勢教練'), findsOneWidget);
    expect(services.liveCoach.enabled.value, isTrue);

    await tester.tap(find.byKey(MeScreenKeys.liveCoach));
    await tester.pump();
    expect(services.liveCoach.enabled.value, isFalse);

    await tester.tap(find.byKey(MeScreenKeys.liveCoach));
    await tester.pump();
    expect(services.liveCoach.enabled.value, isTrue);
  });

  testWidgets('AI 與授權說明列出模型授權與 MediaPipe 使用量統計及關閉方式', (tester) async {
    await pumpMe(tester);
    await tester.tap(find.byKey(MeScreenKeys.aiNotice));
    await tester.pumpAndSettle();

    final body = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere((text) => text.contains('Pose Landmarker'));
    expect(body, contains('Apache License 2.0'));
    expect(body, contains('使用量統計'));
    expect(body, contains('關閉即時姿勢教練'));
    expect(find.byKey(MeScreenKeys.licenses), findsOneWidget);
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
}
