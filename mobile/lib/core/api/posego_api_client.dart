import '../sync/capture_session_record.dart';

/// API 回傳非 2xx、無法連線或逾時。
///
/// [statusCode] 為 null 代表沒有拿到回應（網路錯誤、逾時）。
class ApiException implements Exception {
  const ApiException(this.statusCode, [this.message]);

  final int? statusCode;
  final String? message;

  bool get isNetworkError => statusCode == null;

  /// 重試也不會成功的錯誤（請求本身被拒絕）。401／408／429 與 5xx 可能是暫時的，不算。
  bool get isPermanentRejection {
    final code = statusCode;
    return code != null &&
        code >= 400 &&
        code < 500 &&
        code != 401 &&
        code != 408 &&
        code != 429;
  }

  @override
  String toString() =>
      'ApiException($statusCode${message == null ? '' : ', $message'})';
}

/// 伺服器上的一筆收藏。
class RemoteFavorite {
  const RemoteFavorite({required this.poseSlug, required this.createdAt});

  final String poseSlug;

  /// 伺服器記錄的時間，同步衝突時以它為準。
  final DateTime createdAt;
}

/// 寫到伺服器的一次同意或明確拒絕（`POST /api/v1/consents`）。
///
/// 時間不送：伺服器以收到的時間為準（THREAT_MODEL §6.2）。
class ConsentSubmission {
  const ConsentSubmission({
    required this.purpose,
    required this.granted,
    required this.policyVersion,
    required this.policyLocale,
    required this.policyTextSha256,
    required this.source,
    this.appVersion,
  });

  /// 用途代碼，例如 `cloud_photo_critique`。
  final String purpose;
  final bool granted;
  final String policyVersion;
  final String policyLocale;
  final String policyTextSha256;

  /// `ios`、`android` 或 `web`。
  final String source;
  final String? appVersion;

  Map<String, Object?> toJson() => {
    'purpose': purpose,
    'granted': granted,
    'policy_version': policyVersion,
    'policy_locale': policyLocale,
    'policy_text_sha256': policyTextSha256,
    'source': source,
    'app_version': ?appVersion,
  };
}

/// 收藏、拍攝 session、同意與帳號的 API（`/api/v1/favorites`、`/sessions`、`/consents`、`/me`）。
///
/// 姿勢與推薦 API 的 client 在 #34，合併時再統一。
abstract class PoseGoApiClient {
  Future<List<RemoteFavorite>> listFavorites();

  /// 新增收藏，回傳伺服器記錄的收藏時間。伺服器回 409（已收藏）視為成功，時間回 null。
  Future<DateTime?> addFavorite(String poseSlug);

  /// 移除收藏。伺服器回 404（本來就不在）視為成功。
  Future<void> removeFavorite(String poseSlug);

  /// 上傳 session metadata。同一個 clientSessionId 重送是安全的。
  Future<void> createSession(CaptureSessionRecord record);

  /// 寫入一次同意或明確拒絕。同一政策版本重送是安全的（伺服器不重複記錄）。
  Future<void> recordConsent(ConsentSubmission submission);

  /// 撤回該用途的有效同意。沒有有效同意時伺服器不做事，重送是安全的。
  Future<void> withdrawConsent(String purpose);

  /// 刪除目前登入的帳號與伺服器上的資料（`DELETE /api/v1/me`）。
  Future<void> deleteAccount();
}
