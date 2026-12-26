import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/capture/photo_store.dart';
import 'package:posego/core/sync/capture_session_record.dart';
import 'package:posego/core/sync/capture_session_recorder.dart';
import 'package:posego/features/capture/capture_controls.dart';
import 'package:posego/features/capture/capture_session_screen.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

class _RecordingRecorder implements CaptureSessionRecorder {
  final records = <CaptureSessionRecord>[];

  @override
  Future<void> record(CaptureSessionRecord record) async => records.add(record);

  @override
  Future<void> flushPending() async {}
}

/// 即使記錄失敗（丟例外）也不能影響離開拍攝畫面。
class _ThrowingRecorder implements CaptureSessionRecorder {
  @override
  Future<void> record(CaptureSessionRecord record) =>
      Future.error(StateError('upload failed'));

  @override
  Future<void> flushPending() async {}
}

void main() {
  late GoRouter router;
  late PhotoCameraService camera;

  setUp(() {
    camera = PhotoCameraService(tick: const Duration(milliseconds: 10));
    router = createAppRouter(
      initialLocation: Routes.captureSessionFor('beach-sit-knees'),
    );
  });
  tearDown(() => router.dispose());

  // #85：倒數、連拍與自動倒數在齒輪打開的設定面板裡。用固定時間 pump 而不是
  // pumpAndSettle，倒數中開面板才不會把倒數整個跑完。
  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(CaptureControlKeys.settings));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> closeSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(CaptureControlKeys.settingsDone));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> pickInSettings(WidgetTester tester, String label) async {
    await openSettings(tester);
    await tester.tap(
      find.descendant(
        of: find.byKey(CaptureControlKeys.settingsSheet),
        matching: find.text(label),
      ),
    );
    await tester.pump();
    await closeSettings(tester);
  }

  Future<void> pumpSession(
    WidgetTester tester,
    CaptureSessionRecorder recorder, {
    CameraService? withCamera,
  }) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(
          gateway: FakeCameraPermissionGateway(
            currentStatus: CameraPermissionStatus.granted,
          ),
          camera: withCamera ?? camera,
          photoStore: InMemoryPhotoStore(),
          captureSessions: recorder,
        ),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
    // 手動快門測試要直接拍：倒數設「關」（#85）。
    await pickInSettings(tester, '關');
  }

  /// 手動快門拍一張，進檢視頁後回到拍攝畫面。
  Future<void> shoot(WidgetTester tester, {int times = 1}) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(find.byKey(CaptureSessionKeys.shutter));
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
    }
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.tap(find.byKey(CaptureSessionKeys.close));
    await tester.pumpAndSettle();
  }

  testWidgets('手動拍幾張後離開：上傳姿勢、場景、時間、實際存檔張數', (tester) async {
    final recorder = _RecordingRecorder();
    await pumpSession(tester, recorder);

    await shoot(tester, times: 3);
    await leave(tester);

    expect(find.byKey(ScreenKeys.captureSession), findsNothing);
    final record = recorder.records.single;
    expect(record.poseSlug, 'beach-sit-knees');
    expect(record.sceneSlug, 'beach');
    expect(record.photoCount, camera.photosTaken);
    expect(record.photoCount, 3);
    expect(record.usedCountdown, isFalse); // 只用手動快門
    expect(record.endedAt.isBefore(record.startedAt), isFalse);
    expect(record.clientSessionId, hasLength(36));
    // 上傳內容只有 metadata。
    final keys = record.toJson().keys;
    for (final forbidden in ['photo', 'photos', 'keypoints', 'image']) {
      expect(keys, isNot(contains(forbidden)));
    }
  });

  testWidgets('用倒數拍：usedCountdown 為 true，張數為實際存檔張數', (tester) async {
    final recorder = _RecordingRecorder();
    await pumpSession(tester, recorder);

    await pickInSettings(tester, '3 秒');
    await tester.tap(find.byKey(CaptureControlKeys.shutter));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.captureReview), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await leave(tester);

    final record = recorder.records.single;
    expect(record.usedCountdown, isTrue);
    expect(record.photoCount, camera.photosTaken);
    expect(record.photoCount, greaterThan(0));
  });

  testWidgets('一張都沒拍就離開：不上傳', (tester) async {
    final recorder = _RecordingRecorder();
    await pumpSession(tester, recorder);

    await leave(tester);

    expect(recorder.records, isEmpty);
  });

  testWidgets('stub 相機沒有實際存檔：不算拍了照，不上傳', (tester) async {
    final recorder = _RecordingRecorder();
    await pumpSession(tester, recorder, withCamera: StubCameraService());

    await tester.tap(find.byKey(CaptureSessionKeys.shutter));
    await tester.pumpAndSettle();
    await leave(tester);

    expect(recorder.records, isEmpty);
  });

  testWidgets('記錄失敗不影響離開畫面', (tester) async {
    await pumpSession(tester, _ThrowingRecorder());

    await shoot(tester);
    await leave(tester);

    expect(find.byKey(ScreenKeys.captureSession), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
