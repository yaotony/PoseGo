import 'package:flutter/foundation.dart';

/// 登入狀態與 API token 的來源。
///
/// 目前 App 還沒有登入畫面，所以只有 [InMemoryAuthSession]：預設未登入，開發與測試時
/// 用假 token 登入。之後接 OIDC 登入 UI 的票只要提供另一個實作（token 放 Keychain／
/// Keystore，過期時 refresh），同步與上傳的程式不用改。
///
/// 狀態改變時（登入、登出）要通知 listener。
abstract class AuthSession implements Listenable {
  bool get isSignedIn;

  /// 目前可用的 access token；未登入、或暫時拿不到（例如 refresh 失敗）時回 null。
  Future<String?> accessToken();

  /// 登入：改用 [token]（OIDC ID token）作為 API token 並通知 listener。
  void signIn(String token);

  /// 登出（例如刪除帳號後）。已登出時不做事。
  void signOut();
}

/// 記憶體內的 [AuthSession]：預設未登入，[signIn] 後用給定的 token。
class InMemoryAuthSession extends ChangeNotifier implements AuthSession {
  // ignore: prefer_initializing_formals
  InMemoryAuthSession({String? token}) : _token = token;

  String? _token;

  @override
  bool get isSignedIn => _token != null;

  @override
  Future<String?> accessToken() async => _token;

  @override
  void signIn(String token) {
    _token = token;
    notifyListeners();
  }

  @override
  void signOut() {
    if (_token == null) return;
    _token = null;
    notifyListeners();
  }
}
