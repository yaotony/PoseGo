import '../api/posego_api_client.dart';
import '../auth/auth_session.dart';

/// 刪除帳號：登入時先刪伺服器上的帳號與資料，成功後清掉這支手機上的資料並登出。
///
/// - 已登入且有 API（[client] 不為 null）：呼叫 `DELETE /api/v1/me`；失敗就丟 [ApiException]，
///   本機資料與登入狀態都不動，使用者可以再試一次。
/// - 未登入（或沒有設定 API 位址）：伺服器上沒有這個人的資料，只清本機。
class AccountService {
  AccountService({
    required this.auth,
    required this.eraseLocalData,
    this.client,
  });

  final AuthSession auth;
  final PoseGoApiClient? client;

  /// 清除這支手機上屬於使用者的資料（收藏、最近開啟、同意紀錄等）。
  final Future<void> Function() eraseLocalData;

  /// 刪除帳號會不會連伺服器一起刪（畫面依此顯示不同的說明）。
  bool get deletesServerAccount => auth.isSignedIn && client != null;

  Future<void> deleteAccount() async {
    final api = client;
    if (auth.isSignedIn && api != null) await api.deleteAccount();
    await eraseLocalData();
    auth.signOut();
  }
}
