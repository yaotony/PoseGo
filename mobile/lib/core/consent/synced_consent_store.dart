import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/posego_api_client.dart';
import '../auth/auth_session.dart';
import 'consent_store.dart';

/// 在本機 [ConsentStore] 外面加一層同步：登入後把同意與撤回寫到 `/api/v1/consents`。
///
/// - **本機為準、先生效**：[setGranted] 先寫本機並通知畫面，網路結果不影響目前狀態。
/// - **只同步 [ConsentPurpose.syncsToServer] 的用途**：裝置端姿勢辨識只存本機。
/// - **失敗補送**：要送的用途記在 shared_preferences（[pendingKey]），送成功才移除；
///   App 啟動（[start]）、登入、下一次變更時再送。送的永遠是該用途「目前」的本機決定，
///   中間改過幾次都只送最後一次。
/// - 暫時性失敗（網路、逾時、5xx、401、429）留著下次送；被伺服器明確拒絕的（其他 4xx）丟掉。
/// - 未登入不記待送：沒有帳號就沒有伺服器紀錄要寫。登入時把目前的本機決定排入待送
///   （伺服器對同一政策版本的同意與重複撤回都是冪等的，重送安全）。
/// - 登出時清空待送：那些決定屬於前一個帳號。
/// - 同意需要畫面顯示的說明（[ConsentNotice]）才能舉證；沒有說明的同意（例如 #40 之前
///   存的本機紀錄）不送，等使用者下次在畫面上操作。撤回不需要說明。
class SyncedConsentStore extends ChangeNotifier implements ConsentStore {
  SyncedConsentStore({
    required ConsentStore local,
    required this.client,
    required this.auth,
    required this.prefs,
    required this.source,
    this.appVersion,
    // ignore: prefer_initializing_formals
  }) : _local = local {
    _local.addListener(notifyListeners);
    auth.addListener(_onAuthChanged);
  }

  static const pendingKey = 'posego.consent.pendingSync';

  final PoseGoApiClient client;
  final AuthSession auth;
  final SharedPreferences prefs;

  /// `ios`、`android` 或 `web`。
  final String source;
  final String? appVersion;
  final ConsentStore _local;

  Future<void>? _flushing;
  bool _rerun = false;

  /// 還沒送成功的用途（測試與除錯用）。
  Set<ConsentPurpose> get pending => _loadPending();

  /// App 啟動後呼叫：已登入就把目前的本機決定排入待送並送出。
  Future<void> start() {
    if (!auth.isSignedIn) return Future.value();
    _enqueue(_syncedPurposesWithRecord());
    return flushPending();
  }

  /// 送出待送的決定；進行中時排在目前這輪之後再跑一輪。回傳的 Future 不會失敗。
  Future<void> flushPending() {
    final running = _flushing;
    if (running != null) {
      _rerun = true;
      return running;
    }
    return _flushing = _flushLoop().whenComplete(() => _flushing = null);
  }

  Future<void> _flushLoop() async {
    do {
      _rerun = false;
      await _flushOnce();
    } while (_rerun && auth.isSignedIn);
  }

  Future<void> _flushOnce() async {
    try {
      for (final purpose in _loadPending()) {
        if (!auth.isSignedIn) return;
        final record = _local.recordOf(purpose);
        try {
          if (record != null) await _send(record);
        } on ApiException catch (e) {
          if (!e.isPermanentRejection) continue; // 之後再試
          debugPrint('丟棄被伺服器拒絕的同意紀錄：${purpose.code} $e');
        }
        if (!auth.isSignedIn) return; // 送出期間登出：待送已清空，不要寫回去
        // 送出期間又改過這個用途：留著，下一輪送最新的決定。
        if (!identical(_local.recordOf(purpose), record)) {
          _rerun = true;
          continue;
        }
        await _savePending(_loadPending()..remove(purpose));
      }
    } catch (e) {
      debugPrint('同步同意紀錄失敗：$e');
    }
  }

  Future<void> _send(ConsentRecord record) async {
    if (!record.granted) {
      await client.withdrawConsent(record.purpose.code);
      return;
    }
    final notice = record.notice;
    if (notice == null) return; // 沒有說明無法舉證，不送（見類別說明）
    await client.recordConsent(
      ConsentSubmission(
        purpose: record.purpose.code,
        granted: true,
        policyVersion: record.policyVersion,
        policyLocale: notice.locale,
        policyTextSha256: notice.textSha256,
        source: source,
        appVersion: appVersion,
      ),
    );
  }

  Iterable<ConsentPurpose> _syncedPurposesWithRecord() => ConsentPurpose.values
      .where((p) => p.syncsToServer && _local.recordOf(p) != null);

  void _enqueue(Iterable<ConsentPurpose> purposes) {
    final pending = _loadPending()..addAll(purposes);
    unawaited(_savePending(pending));
  }

  void _onAuthChanged() {
    if (auth.isSignedIn) {
      unawaited(start());
    } else {
      unawaited(prefs.remove(pendingKey));
    }
  }

  Set<ConsentPurpose> _loadPending() {
    final codes = (prefs.getStringList(pendingKey) ?? const []).toSet();
    return {
      for (final purpose in ConsentPurpose.values)
        if (codes.contains(purpose.code)) purpose,
    };
  }

  Future<void> _savePending(Set<ConsentPurpose> pending) => pending.isEmpty
      ? prefs.remove(pendingKey)
      : prefs.setStringList(pendingKey, [for (final p in pending) p.code]);

  // --- ConsentStore：本機為準，登入時排入待送 ---

  @override
  ConsentRecord? recordOf(ConsentPurpose purpose) => _local.recordOf(purpose);

  @override
  bool isGranted(ConsentPurpose purpose) => _local.isGranted(purpose);

  @override
  bool needsPrompt(ConsentPurpose purpose) => _local.needsPrompt(purpose);

  @override
  void setGranted(
    ConsentPurpose purpose,
    bool granted, {
    ConsentNotice? notice,
    ConsentSource source = ConsentSource.settings,
  }) {
    _local.setGranted(purpose, granted, notice: notice, source: source);
    if (!purpose.syncsToServer || !auth.isSignedIn) return;
    // 先同步寫入待送，App 在送出前被關掉也能補送。
    final pending = _loadPending()..add(purpose);
    unawaited(_savePending(pending).then((_) => flushPending()));
  }

  /// 清除本機紀錄與待送（刪除帳號時用），不會送出撤回。
  @override
  void clear() {
    unawaited(prefs.remove(pendingKey));
    _local.clear();
  }

  @override
  void dispose() {
    _local.removeListener(notifyListeners);
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
