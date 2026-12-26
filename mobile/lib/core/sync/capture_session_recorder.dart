import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/posego_api_client.dart';
import '../auth/auth_session.dart';
import 'capture_session_record.dart';

/// 拍攝結束時記錄這次拍攝（上傳 metadata）。
///
/// 實作一定不能丟例外也不能擋住畫面：記錄失敗不影響拍攝。
abstract class CaptureSessionRecorder {
  /// 記錄一次拍攝。回傳的 Future 不會失敗。
  Future<void> record(CaptureSessionRecord record);

  /// 補送先前沒送成的紀錄（App 啟動時呼叫）。回傳的 Future 不會失敗。
  Future<void> flushPending();
}

/// 不上傳任何東西：[AppServices] 沒指定時的預設值。
class NoopCaptureSessionRecorder implements CaptureSessionRecorder {
  const NoopCaptureSessionRecorder();

  @override
  Future<void> record(CaptureSessionRecord record) async {}

  @override
  Future<void> flushPending() async {}
}

/// 登入後上傳 session；失敗的留在本機 queue，下次啟動（或下次拍攝）補送。
///
/// - 未登入不記錄也不排隊：沒有帳號就沒有東西要上傳。
/// - 登出時清空 queue：還沒送出的紀錄屬於前一個帳號，不能被下一個登入的帳號送出。
/// - 暫時性失敗（網路、逾時、5xx、401、429）留在 queue；被伺服器明確拒絕的（其他 4xx）
///   重送也不會成功，直接丟棄，避免卡住後面的紀錄。
/// - queue 最多 [maxQueued] 筆，滿了丟最舊的。
class QueuedCaptureSessionRecorder implements CaptureSessionRecorder {
  QueuedCaptureSessionRecorder({
    required this.client,
    required this.auth,
    required this.prefs,
  }) {
    auth.addListener(_onAuthChanged);
  }

  static const queueKey = 'posego.sessionQueue';
  static const maxQueued = 50;

  final PoseGoApiClient client;
  final AuthSession auth;
  final SharedPreferences prefs;

  Future<void>? _flushing;

  /// 還沒送出的筆數（測試與除錯用）。
  int get pendingCount => _load().length;

  @override
  Future<void> record(CaptureSessionRecord record) async {
    try {
      if (!auth.isSignedIn) return;
      final queue = _load()..add(record);
      while (queue.length > maxQueued) {
        queue.removeAt(0);
      }
      await _save(queue);
      await flushPending();
    } catch (e) {
      // 記錄失敗不能影響拍攝；留在 queue 的下次補送。
      debugPrint('記錄拍攝 session 失敗：$e');
    }
  }

  @override
  Future<void> flushPending() async {
    final running = _flushing;
    if (running != null) return running;
    return _flushing = _flush().whenComplete(() => _flushing = null);
  }

  Future<void> _flush() async {
    try {
      if (!auth.isSignedIn) return;
      var queue = _load();
      while (queue.isNotEmpty) {
        final sentId = queue.first.clientSessionId;
        try {
          await client.createSession(queue.first);
        } on ApiException catch (e) {
          if (!e.isPermanentRejection) return; // 之後再試
          debugPrint('丟棄被伺服器拒絕的 session：$e');
        }
        if (!auth.isSignedIn) return; // 送出期間登出了：queue 已被清掉，不要寫回去
        // 重新讀取：送出期間可能有新紀錄加入 queue。
        queue = _load()..removeWhere((r) => r.clientSessionId == sentId);
        await _save(queue);
      }
    } catch (e) {
      debugPrint('補送拍攝 session 失敗：$e');
    }
  }

  void _onAuthChanged() {
    if (auth.isSignedIn) {
      unawaited(flushPending());
    } else {
      unawaited(prefs.remove(queueKey));
    }
  }

  List<CaptureSessionRecord> _load() {
    final raw = prefs.getStringList(queueKey) ?? const [];
    final records = <CaptureSessionRecord>[];
    for (final item in raw) {
      try {
        records.add(
          CaptureSessionRecord.fromJson(
            jsonDecode(item) as Map<String, Object?>,
          ),
        );
      } on Object {
        // 壞掉的項目直接略過（下次存檔時就被清掉）。
      }
    }
    return records;
  }

  Future<void> _save(List<CaptureSessionRecord> queue) => prefs.setStringList(
    queueKey,
    [for (final r in queue) jsonEncode(r.toJson())],
  );

  void dispose() => auth.removeListener(_onAuthChanged);
}
