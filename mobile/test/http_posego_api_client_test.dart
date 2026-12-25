import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/api/http_posego_api_client.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';

import 'helpers/fake_api_client.dart';

/// 對本機的 [HttpServer] 測 HTTP client：路徑、標頭、body 與錯誤對應。
void main() {
  late HttpServer server;
  late InMemoryAuthSession auth;
  late HttpPoseGoApiClient client;
  final requests =
      <({String method, String path, String? auth, String body})>[];
  var status = 200;
  var responseBody = '';

  setUp(() async {
    requests.clear();
    status = 200;
    responseBody = '';
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      requests.add((
        method: request.method,
        path: request.uri.path,
        auth: request.headers.value(HttpHeaders.authorizationHeader),
        body: body,
      ));
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(responseBody);
      await request.response.close();
    });
    auth = InMemoryAuthSession(token: 'fake-token');
    client = HttpPoseGoApiClient(
      baseUrl: Uri.parse('http://127.0.0.1:${server.port}/api/v1/'),
      auth: auth,
      timeout: const Duration(seconds: 2),
    );
  });

  tearDown(() async {
    client.close();
    await server.close(force: true);
  });

  test('listFavorites：GET /favorites，帶 Bearer token，解析 items', () async {
    responseBody = jsonEncode({
      'items': [
        {'pose_slug': 'a', 'created_at': '2026-12-25T10:00:00Z'},
        {'pose_slug': 'b', 'created_at': '2026-12-24T10:00:00Z'},
      ],
    });
    final items = await client.listFavorites();

    expect(items.map((i) => i.poseSlug), ['a', 'b']);
    expect(items.first.createdAt, DateTime.utc(2026, 12, 25, 10));
    expect(requests.single.method, 'GET');
    expect(requests.single.path, '/api/v1/favorites');
    expect(requests.single.auth, 'Bearer fake-token');
  });

  test('addFavorite：POST body 是 pose_slug，回傳伺服器時間；409 視為已存在（回 null）', () async {
    status = 201;
    responseBody = jsonEncode({
      'pose_slug': 'a',
      'created_at': '2026-12-25T10:00:00Z',
    });
    expect(await client.addFavorite('a'), DateTime.utc(2026, 12, 25, 10));
    expect(requests.single.method, 'POST');
    expect(jsonDecode(requests.single.body), {'pose_slug': 'a'});

    status = 409;
    responseBody = '{"error":{"code":"conflict"}}';
    expect(await client.addFavorite('a'), isNull);
  });

  test('removeFavorite：DELETE /favorites/{slug}；404 視為已不存在', () async {
    status = 204;
    await client.removeFavorite('beach-look-back');
    expect(requests.single.method, 'DELETE');
    expect(requests.single.path, '/api/v1/favorites/beach-look-back');

    status = 404;
    responseBody = '{"error":{"code":"not_found"}}';
    await client.removeFavorite('beach-look-back');
  });

  test('createSession：POST /sessions，body 只有 metadata 欄位', () async {
    status = 201;
    responseBody = '{}';
    await client.createSession(sampleRecord());

    final request = requests.single;
    expect(request.path, '/api/v1/sessions');
    final json = jsonDecode(request.body) as Map<String, Object?>;
    expect(json['photo_count'], 3);
    expect(json['used_countdown'], isTrue);
    expect(
      json.keys.where((k) => k.contains('photo') && k != 'photo_count'),
      isEmpty,
    );
    expect(json.keys, isNot(contains('keypoints')));
  });

  test('recordConsent：POST /consents，body 含條款語系與雜湊、不送時間', () async {
    status = 201;
    responseBody = '{}';
    await client.recordConsent(
      ConsentSubmission(
        purpose: 'cloud_photo_critique',
        granted: true,
        policyVersion: '2026-12-25',
        policyLocale: 'zh-Hant-TW',
        policyTextSha256: 'a' * 64,
        source: 'android',
        appVersion: '0.1.0+1',
      ),
    );
    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/api/v1/consents');
    expect(jsonDecode(request.body), {
      'purpose': 'cloud_photo_critique',
      'granted': true,
      'policy_version': '2026-12-25',
      'policy_locale': 'zh-Hant-TW',
      'policy_text_sha256': 'a' * 64,
      'source': 'android',
      'app_version': '0.1.0+1',
    });
  });

  test('recordConsent：沒有 app 版本時不送這個欄位', () async {
    status = 201;
    responseBody = '{}';
    await client.recordConsent(
      ConsentSubmission(
        purpose: 'cloud_photo_critique',
        granted: false,
        policyVersion: 'v1',
        policyLocale: 'en',
        policyTextSha256: 'b' * 64,
        source: 'ios',
      ),
    );
    final json = jsonDecode(requests.single.body) as Map<String, Object?>;
    expect(json.containsKey('app_version'), isFalse);
  });

  test('withdrawConsent 與 deleteAccount 的路徑與方法', () async {
    status = 200;
    responseBody = '{}';
    await client.withdrawConsent('cloud_photo_critique');
    status = 204;
    responseBody = '';
    await client.deleteAccount();
    expect(requests.map((r) => '${r.method} ${r.path}'), [
      'POST /api/v1/consents/cloud_photo_critique/withdraw',
      'DELETE /api/v1/me',
    ]);
    expect(requests.every((r) => r.auth == 'Bearer fake-token'), isTrue);
  });

  test('deleteAccount 失敗時丟 ApiException', () async {
    status = 503;
    responseBody = '{"error":{"code":"not_ready"}}';
    await expectLater(
      client.deleteAccount(),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'code', 503)),
    );
  });

  test('非 2xx 轉成 ApiException，訊息只有錯誤碼', () async {
    status = 422;
    responseBody = '{"error":{"code":"validation_error","message":"含個資的訊息"}}';
    await expectLater(
      client.createSession(sampleRecord()),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.message, 'message', 'validation_error')
            .having((e) => e.isPermanentRejection, 'permanent', isTrue),
      ),
    );

    status = 503;
    responseBody = 'not json';
    await expectLater(
      client.listFavorites(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.isPermanentRejection,
          'permanent',
          isFalse,
        ),
      ),
    );
  });

  test('沒有 token：不送出請求，直接 401', () async {
    auth.signOut();
    await expectLater(
      client.listFavorites(),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'code', 401)),
    );
    expect(requests, isEmpty);
  });

  test('連不上伺服器：ApiException 且 isNetworkError', () async {
    await server.close(force: true);
    await expectLater(
      client.listFavorites(),
      throwsA(isA<ApiException>().having((e) => e.isNetworkError, 'net', true)),
    );
  });
}
