import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_session.dart';
import 'membership_api.dart';
import 'membership_status.dart';

/// 會員才有的功能。
enum MembershipFeature {
  allPoses,
  allCompositionModes,
  autoCountdownAndBurst,
  hiResOriginal,
  cloudSync,
  adFree,
  earlyAccess,
  advancedCoach,
}

/// 會員狀態的本機快取，離線時沿用。
abstract class MembershipCache {
  MembershipStatus? load();

  void save(MembershipStatus? status);
}

class InMemoryMembershipCache implements MembershipCache {
  InMemoryMembershipCache([this._status]);

  MembershipStatus? _status;

  @override
  MembershipStatus? load() => _status;

  @override
  void save(MembershipStatus? status) => _status = status;
}

/// 用 shared_preferences 存在本機；寫入不等結果。只存會員狀態，不存收據。
class SharedPrefsMembershipCache implements MembershipCache {
  SharedPrefsMembershipCache(this._prefs);

  static const key = 'posego.membership.status';

  final SharedPreferences _prefs;

  @override
  MembershipStatus? load() {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return MembershipStatus.fromJson(
        _decode(raw),
        source: MembershipSource.cache,
      );
    } on FormatException {
      return null;
    }
  }

  static Map<String, Object?> _decode(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('快取格式不對');
    }
    return decoded;
  }

  @override
  void save(MembershipStatus? status) {
    if (status == null) {
      _prefs.remove(key);
    } else {
      _prefs.setString(key, jsonEncode(status.toJson()));
    }
  }
}

/// 會員閘門：整個 App 判斷「這個功能開放了嗎」的唯一入口。
///
/// - 啟動時讀本機快取（[MembershipSource.cache]），登入後向伺服器更新。
/// - 離線時沿用快取，但到期日再加 [offlineGrace] 還沒更新就鎖住。
/// - 登出時回到免費並清除快取。
class MembershipGate extends ChangeNotifier
    implements ValueListenable<MembershipStatus> {
  MembershipGate({
    required MembershipCache cache,
    MembershipApi? api,
    required AuthSession auth,
    DateTime Function()? now,
    this.offlineGrace = const Duration(hours: 72),
  }) : _cache = cache,
       // ignore: prefer_initializing_formals
       _api = api,
       // ignore: prefer_initializing_formals
       _auth = auth,
       _now = now ?? DateTime.now {
    final cached = cache.load();
    _status =
        cached?.withSource(MembershipSource.cache) ?? MembershipStatus.free;
  }

  /// 永遠是會員的閘門（測試與預覽用）。
  factory MembershipGate.member({DateTime? expiresAt}) {
    final gate = MembershipGate(
      cache: InMemoryMembershipCache(),
      auth: InMemoryAuthSession(),
    );
    gate._status = MembershipStatus(
      active: true,
      plan: MembershipPlan.yearly,
      expiresAt: expiresAt,
      platform: 'apple',
      source: MembershipSource.server,
    );
    return gate;
  }

  final MembershipCache _cache;
  final MembershipApi? _api;
  final AuthSession _auth;
  final DateTime Function() _now;

  /// 到期日之後還能沿用快取的時間（離線寬限）。
  final Duration offlineGrace;

  late MembershipStatus _status;
  bool _started = false;

  @override
  MembershipStatus get value => _status;

  /// 目前是不是有效會員。
  bool get isMember {
    if (!_status.active) return false;
    final expires = _status.expiresAt;
    return expires == null || _now().isBefore(expires.add(offlineGrace));
  }

  /// 目前八項功能都只給會員。
  bool isUnlocked(MembershipFeature feature) => isMember;

  /// 開始監聽登入狀態：登入就更新會員狀態，登出就回到免費並清除快取。
  void start() {
    if (_started) return;
    _started = true;
    _auth.addListener(_onAuthChanged);
    if (_auth.isSignedIn) refresh();
  }

  void _onAuthChanged() {
    if (_auth.isSignedIn) {
      refresh();
    } else {
      _status = MembershipStatus.free;
      _cache.save(null);
      notifyListeners();
    }
  }

  /// 向伺服器更新會員狀態。未登入或沒有 API 時不做事；失敗（離線、伺服器錯誤）沿用快取。
  Future<void> refresh() async {
    final api = _api;
    if (api == null || !_auth.isSignedIn) return;
    try {
      final fetched = await api.fetchMembership();
      // 等待期間若已登出，丟掉這份結果。
      if (!_auth.isSignedIn) return;
      applyServerStatus(fetched);
    } on Exception catch (e) {
      debugPrint('更新會員狀態失敗，沿用快取：${e.runtimeType}');
    }
  }

  /// 寫入伺服器回報的狀態（購買驗證或更新後），同時更新快取。
  void applyServerStatus(MembershipStatus status) {
    _status = status.withSource(MembershipSource.server);
    _cache.save(_status);
    notifyListeners();
  }

  @override
  void dispose() {
    if (_started) _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
