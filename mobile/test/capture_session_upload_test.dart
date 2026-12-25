import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/sync/capture_session_record.dart';
import 'package:posego/core/sync/capture_session_recorder.dart';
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

  setUp(
    () => router = createAppRouter(
      initialLocation: Routes.captureSessionFor('beach-sit-knees'),
    ),
  );
  tearDown(() => router.dispose());

  Future<void> pumpSession(
    WidgetTester tester,
    CaptureSessionRecorder recorder,
  ) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(
        services: fakeServices(
          // 已允許相機，才會停在拍攝畫面（未允許會換成權限說明頁）。
          gateway: FakeCameraPermissionGateway(
            currentStatus: CameraPermissionStatus.granted,
          ),
          captureSessions: recorder,
        ),
        router: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shoot(WidgetTester tester, {int times = 1}) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(find.byKey(CaptureSessionKeys.shutter));
      await tester.pump();
    }
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.tap(find.byKey(CaptureSessionKeys.close));
    await tester.pumpAndSettle();
  }

  testWidgets('拍了幾張後離開：上傳姿勢、場景、時間、張數、是否用自動倒數', (tester) async {
    final recorder = _RecordingRecorder();
    await pumpSession(tester, recorder);

    await shoot(tester, times: 3);
    await leave(tester);

    expect(find.byKey(ScreenKeys.captureSession), findsNothing);
    final record = recorder.records.single;
    expect(record.poseSlug, 'beach-sit-knees');
    expect(record.sceneSlug, 'beach');
    expect(record.photoCount, 3);
    expect(record.usedCountdown, isTrue); // 預設開啟自動倒數
    expect(record.endedAt.isBefore(record.startedAt), isFalse);
    expect(record.clientSessionId, hasLength(36));
    // 上傳內容只有 metadata。
    final keys = record.toJson().keys;
    for (final forbidden in ['photo', 'photos', 'keypoints', 'image']) {
      expect(keys, isNot(contains(forbidden)));
    }
  });

  testWidgets('關掉自動倒數再拍：usedCountdown 為 false', (tester) async {
    final recorder = _RecordingRecorder();
    await pumpSession(tester, recorder);

    await tester.tap(find.byKey(CaptureSessionKeys.autoCountdown));
    await tester.pump();
    await shoot(tester);
    await leave(tester);

    expect(recorder.records.single.usedCountdown, isFalse);
    expect(recorder.records.single.photoCount, 1);
  });

  testWidgets('一張都沒拍就離開：不上傳', (tester) async {
    final recorder = _RecordingRecorder();
    await pumpSession(tester, recorder);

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
