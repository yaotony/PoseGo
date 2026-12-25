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

/// 收藏與拍攝 session 的 API（`/api/v1/favorites`、`/api/v1/sessions`）。
///
/// 這是 #39 需要的最小集合；姿勢與推薦 API 的 client 在 #34，合併時再統一。
abstract class PoseGoApiClient {
  Future<List<RemoteFavorite>> listFavorites();

  /// 新增收藏，回傳伺服器記錄的收藏時間。伺服器回 409（已收藏）視為成功，時間回 null。
  Future<DateTime?> addFavorite(String poseSlug);

  /// 移除收藏。伺服器回 404（本來就不在）視為成功。
  Future<void> removeFavorite(String poseSlug);

  /// 上傳 session metadata。同一個 clientSessionId 重送是安全的。
  Future<void> createSession(CaptureSessionRecord record);
}
