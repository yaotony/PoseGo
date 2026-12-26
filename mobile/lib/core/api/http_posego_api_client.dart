import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../auth/auth_session.dart';
import '../membership/membership_api.dart';
import '../membership/membership_status.dart';
import '../sync/capture_session_record.dart';
import 'posego_api_client.dart';

/// 以 `dart:io` 的 [HttpClient] 實作 [PoseGoApiClient] 與 [MembershipApi]。
///
/// [baseUrl] 含版本前綴，例如 `http://localhost:8000/api/v1`。每個請求都帶
/// `Authorization: Bearer <token>`，token 向 [AuthSession] 要；拿不到就不送請求，
/// 直接丟 401（不會把請求送出去讓伺服器拒絕）。
class HttpPoseGoApiClient implements PoseGoApiClient, MembershipApi {
  HttpPoseGoApiClient({
    required this.baseUrl,
    required this.auth,
    HttpClient? httpClient,
    this.timeout = const Duration(seconds: 15),
  }) : _http = httpClient ?? HttpClient();

  final Uri baseUrl;
  final AuthSession auth;
  final Duration timeout;
  final HttpClient _http;

  @override
  Future<List<RemoteFavorite>> listFavorites() async {
    final body = await _send('GET', '/favorites');
    final items = (body as Map<String, Object?>)['items']! as List<Object?>;
    return [
      for (final item in items.cast<Map<String, Object?>>())
        RemoteFavorite(
          poseSlug: item['pose_slug']! as String,
          createdAt: DateTime.parse(item['created_at']! as String),
        ),
    ];
  }

  @override
  Future<DateTime?> addFavorite(String poseSlug) async {
    try {
      final body = await _send(
        'POST',
        '/favorites',
        body: {'pose_slug': poseSlug},
      );
      return DateTime.parse(
        (body! as Map<String, Object?>)['created_at']! as String,
      );
    } on ApiException catch (e) {
      if (e.statusCode != 409) rethrow;
      return null;
    }
  }

  @override
  Future<void> removeFavorite(String poseSlug) async {
    try {
      await _send('DELETE', '/favorites/${Uri.encodeComponent(poseSlug)}');
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
  }

  @override
  Future<void> createSession(CaptureSessionRecord record) async {
    await _send('POST', '/sessions', body: record.toJson());
  }

  @override
  Future<void> recordConsent(ConsentSubmission submission) async {
    await _send('POST', '/consents', body: submission.toJson());
  }

  @override
  Future<void> withdrawConsent(String purpose) async {
    await _send('POST', '/consents/${Uri.encodeComponent(purpose)}/withdraw');
  }

  @override
  Future<void> deleteAccount() async {
    await _send('DELETE', '/me');
  }

  @override
  Future<MembershipStatus> fetchMembership() async {
    final body = await _send('GET', '/subscriptions/me');
    return _parseMembership(body);
  }

  @override
  Future<MembershipStatus> verifySubscription({
    required String platform,
    required String productId,
    required String receipt,
  }) async {
    final body = await _send(
      'POST',
      '/subscriptions/verify',
      body: {
        'platform': platform,
        'product_id': productId,
        'receipt_or_token': receipt,
      },
    );
    return _parseMembership(body);
  }

  static MembershipStatus _parseMembership(Object? body) {
    try {
      return MembershipStatus.fromJson(body! as Map<String, Object?>);
    } on Object {
      // 回應格式不對：當作暫時性錯誤，不要誤判成已開通或被拒絕。
      throw const ApiException(null, 'bad membership response');
    }
  }

  Future<Object?> _send(String method, String path, {Object? body}) async {
    final token = await auth.accessToken();
    if (token == null) throw const ApiException(401, 'not signed in');
    final prefix = baseUrl.path.replaceFirst(RegExp(r'/+$'), '');
    final url = baseUrl.replace(path: '$prefix$path');
    try {
      return await _roundTrip(method, url, token, body).timeout(timeout);
    } on TimeoutException {
      throw const ApiException(null, 'timeout');
    } on IOException catch (e) {
      throw ApiException(null, e.runtimeType.toString());
    }
  }

  Future<Object?> _roundTrip(
    String method,
    Uri url,
    String token,
    Object? body,
  ) async {
    final request = await _http.openUrl(method, url);
    request.headers
      ..set(HttpHeaders.authorizationHeader, 'Bearer $token')
      ..set(HttpHeaders.acceptHeader, 'application/json');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }
    final response = await request.close();
    final text = await response.transform(utf8.decoder).join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, _errorCode(text));
    }
    return text.isEmpty ? null : jsonDecode(text);
  }

  /// 錯誤封包的 `error.code`（不帶使用者資料，可以放進例外訊息）。
  static String? _errorCode(String text) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, Object?>) {
        final error = decoded['error'];
        if (error is Map<String, Object?>) return error['code'] as String?;
      }
    } on FormatException {
      // 不是 JSON 就沒有錯誤碼。
    }
    return null;
  }

  void close() => _http.close();
}
