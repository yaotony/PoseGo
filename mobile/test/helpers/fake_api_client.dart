import 'dart:async';

import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/sync/capture_session_record.dart';

/// 假的 [PoseGoApiClient]：伺服器狀態放在記憶體，可注入失敗與延遲。
class FakeApiClient implements PoseGoApiClient {
  /// 伺服器上的收藏（slug → 收藏時間）。
  final Map<String, DateTime> serverFavorites = {};

  /// 已收到的 session（含重送）。
  final List<CaptureSessionRecord> sessions = [];

  /// 呼叫紀錄，例如 `add:beach-look-back`、`remove:x`、`list`、`session:<id>`。
  final List<String> calls = [];

  /// 下一次呼叫要丟的錯誤（用完即清）。
  ApiException? failNext;

  /// 設了就一直失敗，直到清掉。
  ApiException? failAll;

  /// 讓 listFavorites 等這個 Completer 完成才回傳，用來測同步進行中的操作。
  Completer<void>? holdList;

  DateTime Function() now = DateTime.now;

  void _maybeFail() {
    final error = failAll ?? failNext;
    failNext = null;
    if (error != null) throw error;
  }

  @override
  Future<List<RemoteFavorite>> listFavorites() async {
    calls.add('list');
    _maybeFail();
    final snapshot = [
      for (final e in serverFavorites.entries)
        RemoteFavorite(poseSlug: e.key, createdAt: e.value),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final hold = holdList;
    if (hold != null) await hold.future;
    return snapshot;
  }

  @override
  Future<DateTime?> addFavorite(String poseSlug) async {
    calls.add('add:$poseSlug');
    _maybeFail();
    if (serverFavorites.containsKey(poseSlug)) return null;
    return serverFavorites[poseSlug] = now();
  }

  @override
  Future<void> removeFavorite(String poseSlug) async {
    calls.add('remove:$poseSlug');
    _maybeFail();
    serverFavorites.remove(poseSlug);
  }

  @override
  Future<void> createSession(CaptureSessionRecord record) async {
    calls.add('session:${record.clientSessionId}');
    _maybeFail();
    sessions.add(record);
  }

  /// 收到的同意（含重送）。
  final List<ConsentSubmission> consents = [];

  /// 伺服器上各用途目前是否有有效同意。
  final Map<String, bool> serverConsent = {};

  /// 是否收過刪除帳號請求（成功的）。
  bool accountDeleted = false;

  /// 讓 deleteAccount 等這個 Completer 完成才回傳，用來測刪除進行中的畫面。
  Completer<void>? holdDelete;

  @override
  Future<void> recordConsent(ConsentSubmission submission) async {
    calls.add('consent:${submission.purpose}:${submission.granted}');
    _maybeFail();
    consents.add(submission);
    serverConsent[submission.purpose] = submission.granted;
  }

  @override
  Future<void> withdrawConsent(String purpose) async {
    calls.add('withdraw:$purpose');
    _maybeFail();
    serverConsent[purpose] = false;
  }

  @override
  Future<void> deleteAccount() async {
    calls.add('deleteAccount');
    final hold = holdDelete;
    if (hold != null) await hold.future;
    _maybeFail();
    accountDeleted = true;
    serverFavorites.clear();
    sessions.clear();
    serverConsent.clear();
  }
}

CaptureSessionRecord sampleRecord({
  String id = '11111111-1111-4111-8111-111111111111',
  int photoCount = 3,
  bool usedCountdown = true,
}) => CaptureSessionRecord(
  clientSessionId: id,
  poseSlug: 'beach-look-back',
  sceneSlug: 'beach',
  startedAt: DateTime.utc(2026, 12, 25, 10),
  endedAt: DateTime.utc(2026, 12, 25, 10, 5),
  photoCount: photoCount,
  usedCountdown: usedCountdown,
);
