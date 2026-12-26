import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/capture/photo_metadata.dart';
import 'package:posego/core/capture/photo_store.dart';
import 'package:posego/core/consent/consent_store.dart';
import 'package:posego/features/capture/capture_session_screen.dart';
import 'package:posego/features/capture/shutter_controller.dart';
import 'package:posego/features/me/me_screen.dart';

import 'helpers/capture_settings.dart';
import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

class RecordingWriter implements PhotoMetadataWriter {
  RecordingWriter({this.fail = false});

  final bool fail;
  final writes = <(String, PhotoMetadata)>[];

  @override
  Future<void> write(String path, PhotoMetadata metadata) async {
    if (fail) throw StateError('EXIF 寫入失敗');
    writes.add((path, metadata));
  }
}

class FixedLocation implements LocationProvider {
  FixedLocation(this.location);

  final PhotoLocation? location;
  int calls = 0;

  @override
  Future<PhotoLocation?> current({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    calls++;
    return location;
  }
}

final taipei = PhotoLocation(
  latitude: 25.0330,
  longitude: 121.5654,
  altitude: 12,
  timestamp: DateTime.utc(2026, 12, 26, 3, 4, 5),
);

/// 不搬檔案、直接沿用路徑的 store（假相機的路徑不存在）。
class PassthroughStore extends InMemoryPhotoStore {
  @override
  Future<List<CapturedPhoto>> adopt(List<CapturedPhoto> photos) async => photos;
}

void main() {
  group('ShutterController 寫入照片資訊', () {
    ShutterController build({
      required RecordingWriter writer,
      required FixedLocation location,
      required bool consentGranted,
    }) {
      final consent = InMemoryConsentStore()
        ..setGranted(
          ConsentPurpose.photoLocation,
          consentGranted,
          source: ConsentSource.prompt,
        );
      return ShutterController(
        camera: PhotoCameraService()..initialize(),
        store: PassthroughStore(),
        haptic: () async {},
        metadata: writer,
        location: location,
        consent: consent,
      );
    }

    test('有同意：每張照片的 EXIF 都帶拍攝時間與 GPS', () async {
      final writer = RecordingWriter();
      final location = FixedLocation(taipei);
      final controller = build(
        writer: writer,
        location: location,
        consentGranted: true,
      )..burst = 3;
      final outcome = await controller.shutterNow();
      expect(outcome, isA<ShutterCaptured>());
      expect(location.calls, 1);
      expect(writer.writes, hasLength(3));
      for (final (path, meta) in writer.writes) {
        expect(path, endsWith('.jpg'));
        expect(meta.location, same(taipei));
        expect(meta.capturedAt, isNotNull);
      }
    });

    test('沒同意：不取位置，EXIF 不含 GPS 但仍寫時間', () async {
      final writer = RecordingWriter();
      final location = FixedLocation(taipei);
      final controller = build(
        writer: writer,
        location: location,
        consentGranted: false,
      );
      await controller.shutterNow();
      expect(location.calls, 0);
      expect(writer.writes.single.$2.location, isNull);
    });

    test('EXIF 寫入失敗不影響拍照結果', () async {
      final controller = build(
        writer: RecordingWriter(fail: true),
        location: FixedLocation(null),
        consentGranted: true,
      );
      expect(await controller.shutterNow(), isA<ShutterCaptured>());
    });
  });

  group('第一次拍照前詢問', () {
    late GoRouter router;
    late InMemoryConsentStore consent;

    setUp(() {
      router = createAppRouter(initialLocation: Routes.captureSession);
      consent = InMemoryConsentStore()
        ..setGranted(
          ConsentPurpose.onDeviceLiveCoach,
          true,
          source: ConsentSource.prompt,
        );
    });
    tearDown(() => router.dispose());

    Future<void> pump(WidgetTester tester) async {
      useZhTwPhone(tester);
      await tester.pumpWidget(
        PoseGoApp(
          services: fakeServices(
            gateway: FakeCameraPermissionGateway(
              currentStatus: CameraPermissionStatus.granted,
            ),
            consent: consent,
          ),
          router: router,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.captureSession), findsOneWidget);
      await timerOff(tester);
    }

    testWidgets('按「寫入位置」：記錄同意後才拍；之後不再問', (tester) async {
      await pump(tester);
      expect(consent.needsPrompt(ConsentPurpose.photoLocation), isTrue);

      await tester.tap(find.byKey(CaptureSessionKeys.shutter));
      await tester.pumpAndSettle();
      expect(
        find.byKey(CaptureSessionKeys.photoLocationPrompt),
        findsOneWidget,
      );
      expect(find.text('要把拍攝位置寫進照片嗎？'), findsOneWidget);

      await tester.tap(find.byKey(CaptureSessionKeys.photoLocationAccept));
      await tester.pumpAndSettle();
      expect(consent.isGranted(ConsentPurpose.photoLocation), isTrue);
      expect(consent.needsPrompt(ConsentPurpose.photoLocation), isFalse);
      expect(find.byKey(CaptureSessionKeys.photoLocationPrompt), findsNothing);
      // 詢問完直接拍（stub 相機顯示示意提示）。
      expect(find.textContaining('示意畫面'), findsOneWidget);

      await tester.tap(find.byKey(CaptureSessionKeys.shutter));
      await tester.pumpAndSettle();
      expect(find.byKey(CaptureSessionKeys.photoLocationPrompt), findsNothing);
    });

    testWidgets('按「先不要」：記錄不同意，不寫 GPS，也不再問', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(CaptureSessionKeys.shutter));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CaptureSessionKeys.photoLocationDecline));
      await tester.pumpAndSettle();
      expect(consent.isGranted(ConsentPurpose.photoLocation), isFalse);
      expect(consent.needsPrompt(ConsentPurpose.photoLocation), isFalse);

      await tester.tap(find.byKey(CaptureSessionKeys.shutter));
      await tester.pumpAndSettle();
      expect(find.byKey(CaptureSessionKeys.photoLocationPrompt), findsNothing);
    });
  });

  testWidgets('設定頁有「照片寫入拍攝位置」開關，預設關閉，可開啟', (tester) async {
    final router = createAppRouter(initialLocation: Routes.settings);
    addTearDown(router.dispose);
    final consent = grantedConsentStore();
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(consent: consent),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(MeScreenKeys.photoLocation),
      200,
    );
    expect(find.text('照片寫入拍攝位置'), findsOneWidget);
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(MeScreenKeys.photoLocation))
          .value,
      isFalse,
    );
    await tester.ensureVisible(find.byKey(MeScreenKeys.photoLocation));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MeScreenKeys.photoLocation));
    await tester.pumpAndSettle();
    expect(consent.isGranted(ConsentPurpose.photoLocation), isTrue);
  });
}
