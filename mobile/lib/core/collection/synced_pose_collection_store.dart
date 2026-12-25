import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/posego_api_client.dart';
import '../auth/auth_session.dart';
import 'pose_collection_store.dart';

/// 在本機 [PoseCollectionStore]（快取）外面加一層收藏同步。
///
/// - 未登入：完全走本機，不碰網路。
/// - 登入後：每次登入、啟動（[start]）與每次收藏切換都同步一次。
/// - 最近開啟只存本機，不同步。
///
/// ## 合併規則（三方合併）
///
/// 同步時比較三份資料：本機 L、伺服器 S、上次同步後記下的伺服器狀態 B
/// （slug 與當時看到的伺服器收藏時間，存在 shared_preferences，登出時清掉）：
///
/// | 情況 | 處理 |
/// | --- | --- |
/// | L 有、S 有 | 不動 |
/// | L 有、S 沒有、B 沒有 | 本機新增的（含登入前的收藏）：上傳 |
/// | L 有、S 沒有、B 有 | 別的裝置移除了：本機移除 |
/// | S 有、L 沒有、B 沒有 | 別的裝置新增的：拉到本機 |
/// | S 有、L 沒有、B 有 | 本機移除過：刪除伺服器那筆。但若伺服器的收藏時間比 B 記的新（別的裝置在我們移除前後重新收藏），以伺服器較新者為準，拉回本機 |
///
/// 時間只拿伺服器的時間跟伺服器的時間比，不受手機時鐘誤差影響。
/// 上傳失敗的項目不更新 B，下次同步會自然重試，所以不需要另外的待送 queue。
/// 套用結果時只動差異（[PoseCollectionStore.applyRemoteFavorites]），同步進行中的
/// 使用者操作不會被蓋掉。拉下來的項目放在收藏最前面（依伺服器時間新到舊）。
class SyncedPoseCollectionStore extends ChangeNotifier
    implements PoseCollectionStore {
  SyncedPoseCollectionStore({
    required PoseCollectionStore local,
    required this.client,
    required this.auth,
    required this.prefs,
    // ignore: prefer_initializing_formals
  }) : _local = local {
    _base = _loadBase();
    _local.addListener(notifyListeners);
    auth.addListener(_onAuthChanged);
  }

  static const baseKey = 'posego.sync.favoritesBase';

  final PoseGoApiClient client;
  final AuthSession auth;
  final SharedPreferences prefs;
  final PoseCollectionStore _local;

  /// 上次同步後的伺服器狀態：slug → 當時看到的收藏時間（null = 剛由本機上傳、時間未知）。
  late Map<String, DateTime?> _base;
  Future<bool>? _inFlight;
  bool _rerun = false;

  /// App 啟動後呼叫：已登入就同步一次。
  Future<bool> start() => syncNow();

  /// 立刻同步一次；同步進行中時排隊在目前這輪之後再跑一輪。
  /// 成功回 true；未登入、網路或伺服器錯誤回 false（本機資料不受影響）。
  Future<bool> syncNow() {
    if (!auth.isSignedIn) return Future.value(false);
    final running = _inFlight;
    if (running != null) {
      _rerun = true;
      return running;
    }
    return _inFlight = _run();
  }

  Future<bool> _run() async {
    var ok = true;
    try {
      do {
        _rerun = false;
        ok = await _syncOnce();
      } while (_rerun && ok && auth.isSignedIn);
    } finally {
      _inFlight = null;
    }
    return ok;
  }

  Future<bool> _syncOnce() async {
    try {
      final remote = await client.listFavorites();
      if (!auth.isSignedIn) return false;
      final serverTimes = {for (final r in remote) r.poseSlug: r.createdAt};
      final server = serverTimes.keys.toSet();
      final local = _local.favorites.toSet();
      final base = _base.keys.toSet();

      final pushAdd = local.difference(server).difference(base);
      final removeLocal = local.difference(server).intersection(base);
      final pull = <String>{};
      final pushRemove = <String>{};
      for (final slug in server.difference(local)) {
        final seen = _base[slug];
        if (!base.contains(slug)) {
          pull.add(slug);
        } else if (seen != null && serverTimes[slug]!.isAfter(seen)) {
          pull.add(slug); // 伺服器較新者為準
        } else {
          pushRemove.add(slug);
        }
      }

      // 這一輪結束後伺服器上的狀態：成功的上傳才算，失敗的留給下一輪。
      final after = <String, DateTime?>{...serverTimes};
      for (final slug in pushAdd) {
        final result = await _tryPush(() => client.addFavorite(slug));
        if (result.ok) after[slug] = result.value;
      }
      for (final slug in pushRemove) {
        if ((await _tryPush(() => client.removeFavorite(slug))).ok) {
          after.remove(slug);
        }
      }
      if (!auth.isSignedIn) return false; // 同步途中登出：不要把結果寫進本機

      final pullOrdered = pull.toList()
        ..sort((a, b) => serverTimes[b]!.compareTo(serverTimes[a]!));
      _local.applyRemoteFavorites(addToFront: pullOrdered, remove: removeLocal);
      _base = after;
      await _persist();
      return true;
    } catch (e) {
      // 網路、伺服器或回應格式錯誤：本機資料不動，下次同步再試。
      debugPrint('收藏同步失敗：$e');
      return false;
    }
  }

  /// 單項上傳失敗不中斷整輪同步（401 例外：token 失效時後面都會失敗，下一輪再試）。
  Future<({bool ok, DateTime? value})> _tryPush<T>(
    Future<T> Function() push,
  ) async {
    try {
      final value = await push();
      return (ok: true, value: value is DateTime ? value : null);
    } on ApiException catch (e) {
      debugPrint('收藏上傳失敗：$e');
      return (ok: false, value: null);
    }
  }

  void _onAuthChanged() {
    if (auth.isSignedIn) {
      unawaited(syncNow());
    } else {
      // 上次同步的狀態屬於前一個帳號：清掉，免得下一個帳號登入時被誤判成「別處刪除」。
      _base = {};
      unawaited(_persist());
    }
  }

  Future<void> _persist() => prefs.setString(
    baseKey,
    jsonEncode({
      for (final e in _base.entries) e.key: e.value?.toUtc().toIso8601String(),
    }),
  );

  Map<String, DateTime?> _loadBase() {
    final raw = prefs.getString(baseKey);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, Object?>;
      return {
        for (final e in decoded.entries)
          e.key: e.value == null ? null : DateTime.parse(e.value! as String),
      };
    } on Object {
      return {};
    }
  }

  // --- PoseCollectionStore：本機操作 + 登入時觸發同步 ---

  @override
  List<String> get favorites => _local.favorites;

  @override
  List<String> get recents => _local.recents;

  @override
  bool isFavorite(String slug) => _local.isFavorite(slug);

  @override
  bool toggleFavorite(String slug) {
    final nowFavorite = _local.toggleFavorite(slug);
    if (auth.isSignedIn) unawaited(syncNow());
    return nowFavorite;
  }

  @override
  void recordOpened(String slug) => _local.recordOpened(slug);

  @override
  void applyRemoteFavorites({
    List<String> addToFront = const [],
    Set<String> remove = const {},
  }) => _local.applyRemoteFavorites(addToFront: addToFront, remove: remove);

  /// 清除本機收藏與上次同步的狀態（刪除帳號時用），不會刪除伺服器上的收藏。
  @override
  void clear() {
    _base = {};
    unawaited(_persist());
    _local.clear();
  }

  @override
  void dispose() {
    _local.removeListener(notifyListeners);
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
