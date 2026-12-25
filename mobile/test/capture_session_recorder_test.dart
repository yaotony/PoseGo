import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/sync/capture_session_record.dart';
import 'package:posego/core/sync/capture_session_recorder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_api_client.dart';

void main() {
  late FakeApiClient client;
  late InMemoryAuthSession auth;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    client = FakeApiClient();
    auth = InMemoryAuthSession(token: 'fake-token');
  });

  QueuedCaptureSessionRecorder makeRecorder() =>
      QueuedCaptureSessionRecorder(client: client, auth: auth, prefs: prefs);

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  group('CaptureSessionRecord', () {
    test('JSON 只有 metadata 欄位，不含照片或關鍵點', () {
      final json = sampleRecord().toJson();
      expect(json.keys.toSet(), {
        'client_session_id',
        'pose_slug',
        'scene_slug',
        'people_count',
        'capture_mode',
        'started_at',
        'ended_at',
        'photo_count',
        'used_countdown',
      });
      expect(json['started_at'], '2026-12-25T10:00:00.000Z');
    });

    test('toJson／fromJson 可以來回', () {
      final record = sampleRecord();
      final copy = CaptureSessionRecord.fromJson(record.toJson());
      expect(copy.toJson(), record.toJson());
    });

    test('newClientSessionId 是 v4 UUID 格式且不重複', () {
      final ids = {
        for (var i = 0; i < 50; i++) CaptureSessionRecord.newClientSessionId(),
      };
      expect(ids, hasLength(50));
      final pattern = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      expect(ids.every(pattern.hasMatch), isTrue);
    });
  });

  group('QueuedCaptureSessionRecorder', () {
    test('登入時：記錄後立刻上傳，queue 清空', () async {
      final recorder = makeRecorder();
      await recorder.record(sampleRecord());

      expect(client.sessions.map((r) => r.photoCount), [3]);
      expect(recorder.pendingCount, 0);
    });

    test('未登入：不上傳也不排隊', () async {
      auth.signOut();
      final recorder = makeRecorder();
      await recorder.record(sampleRecord());

      expect(client.calls, isEmpty);
      expect(recorder.pendingCount, 0);
    });

    test('上傳失敗：不丟例外、留在 queue；下次啟動補送，同一個 id', () async {
      client.failAll = const ApiException(null, 'offline');
      final recorder = makeRecorder();
      await recorder.record(sampleRecord(id: 'a'));
      await recorder.record(sampleRecord(id: 'b'));
      expect(recorder.pendingCount, 2);
      expect(client.sessions, isEmpty);

      // 重新啟動：新的 recorder 讀同一份 shared_preferences。
      client.failAll = null;
      final restarted = makeRecorder();
      expect(restarted.pendingCount, 2);
      await restarted.flushPending();

      expect(client.sessions.map((r) => r.clientSessionId), ['a', 'b']);
      expect(restarted.pendingCount, 0);
    });

    test('暫時性錯誤（5xx、401、429）都留在 queue，且不跳過前面的', () async {
      final recorder = makeRecorder();
      for (final code in [500, 503, 401, 429, 408]) {
        client.failAll = ApiException(code);
        await recorder.record(sampleRecord(id: 'e$code'));
      }
      expect(recorder.pendingCount, 5);
      client.failAll = null;
      await recorder.flushPending();
      expect(recorder.pendingCount, 0);
      expect(client.sessions.map((r) => r.clientSessionId), [
        'e500',
        'e503',
        'e401',
        'e429',
        'e408',
      ]);
    });

    test('被伺服器明確拒絕（422）的紀錄直接丟棄，不卡住後面的', () async {
      final recorder = makeRecorder();
      client.failAll = const ApiException(null, 'offline');
      await recorder.record(sampleRecord(id: 'bad'));
      await recorder.record(sampleRecord(id: 'good'));
      client.failAll = null;
      client.failNext = const ApiException(422);

      await recorder.flushPending();

      expect(client.sessions.map((r) => r.clientSessionId), ['good']);
      expect(recorder.pendingCount, 0);
    });

    test('登出時清掉還沒送出的 queue，下一個帳號不會送出前一個帳號的紀錄', () async {
      client.failAll = const ApiException(503);
      final recorder = makeRecorder();
      await recorder.record(sampleRecord());
      expect(recorder.pendingCount, 1);

      auth.signOut();
      await settle();
      expect(recorder.pendingCount, 0);

      client.failAll = null;
      auth.signIn('other-user-token');
      await settle();
      expect(client.sessions, isEmpty);
    });

    test('登入時補送先前留下的紀錄', () async {
      client.failAll = const ApiException(503);
      final recorder = makeRecorder();
      await recorder.record(sampleRecord());
      client.failAll = null;

      auth.signOut();
      auth.signIn('fake-token');
      await recorder.record(sampleRecord(id: 'new'));

      expect(client.sessions.map((r) => r.clientSessionId), ['new']);
    });

    test('queue 最多 50 筆，滿了丟最舊的', () async {
      client.failAll = const ApiException(503);
      final recorder = makeRecorder();
      for (var i = 0; i < QueuedCaptureSessionRecorder.maxQueued + 3; i++) {
        await recorder.record(sampleRecord(id: 's$i'));
      }
      expect(recorder.pendingCount, QueuedCaptureSessionRecorder.maxQueued);

      client.failAll = null;
      await recorder.flushPending();
      expect(client.sessions.first.clientSessionId, 's3');
    });

    test('shared_preferences 裡的壞資料不會讓記錄失敗', () async {
      await prefs.setStringList(QueuedCaptureSessionRecorder.queueKey, [
        'not json',
        '{"x": 1}',
      ]);
      final recorder = makeRecorder();
      await recorder.record(sampleRecord());
      expect(client.sessions, hasLength(1));
      expect(recorder.pendingCount, 0);
    });
  });
}
