import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/consent/consent_store.dart';
import 'package:posego/core/consent/synced_consent_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_api_client.dart';

void main() {
  late FakeApiClient client;
  late InMemoryAuthSession auth;
  late SharedPreferences prefs;

  const cloud = ConsentPurpose.cloudPhotoAnalysis;
  const coach = ConsentPurpose.onDeviceLiveCoach;
  final notice = ConsentNotice.fromText(
    locale: 'zh-Hant-TW',
    text: '雲端照片分析\n說明',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    client = FakeApiClient();
    auth = InMemoryAuthSession();
  });

  SyncedConsentStore makeStore({ConsentStore? local}) => SyncedConsentStore(
    local: local ?? SharedPrefsConsentStore(prefs),
    client: client,
    auth: auth,
    prefs: prefs,
    source: 'android',
    appVersion: '0.1.0+1',
  );

  /// 讓 unawaited 的同步跑完。
  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('ConsentNotice.fromText 是顯示文字的 SHA-256', () {
    expect(
      notice.textSha256,
      sha256.convert(utf8.encode('雲端照片分析\n說明')).toString(),
    );
    expect(notice.textSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
  });

  group('未登入', () {
    test('只改本機，不呼叫 API 也不留待送', () async {
      final store = makeStore();
      store.setGranted(cloud, true, notice: notice);
      store.setGranted(cloud, false);
      await settle();

      expect(store.isGranted(cloud), isFalse);
      expect(client.calls, isEmpty);
      expect(store.pending, isEmpty);
    });
  });

  group('已登入', () {
    setUp(() => auth.signIn('token'));

    test('同意：本機先生效，再把政策版本、語系、雜湊、來源送到 API', () async {
      final store = makeStore();
      store.setGranted(cloud, true, notice: notice);
      expect(store.isGranted(cloud), isTrue); // 不等網路
      await settle();

      final sent = client.consents.single;
      expect(sent.purpose, 'cloud_photo_critique');
      expect(sent.granted, isTrue);
      expect(sent.policyVersion, consentPolicyVersion);
      expect(sent.policyLocale, 'zh-Hant-TW');
      expect(sent.policyTextSha256, notice.textSha256);
      expect(sent.source, 'android');
      expect(sent.appVersion, '0.1.0+1');
      expect(store.pending, isEmpty);
    });

    test('撤回：送 withdraw', () async {
      final store = makeStore();
      store.setGranted(cloud, true, notice: notice);
      await settle();
      store.setGranted(cloud, false);
      await settle();

      expect(client.calls, [
        'consent:cloud_photo_critique:true',
        'withdraw:cloud_photo_critique',
      ]);
      expect(client.serverConsent['cloud_photo_critique'], isFalse);
    });

    test('裝置端用途只存本機，不送伺服器', () async {
      final store = makeStore();
      store.setGranted(coach, false);
      store.setGranted(coach, true, notice: notice);
      await settle();

      expect(store.isGranted(coach), isTrue);
      expect(client.calls, isEmpty);
    });

    test('網路失敗：本機狀態不受影響，留在待送，之後補送最新的決定', () async {
      final store = makeStore();
      client.failAll = const ApiException(null, 'offline');
      store.setGranted(cloud, true, notice: notice);
      await settle();
      store.setGranted(cloud, false);
      store.setGranted(cloud, true, notice: notice);
      await settle();

      expect(store.isGranted(cloud), isTrue);
      expect(store.pending, {cloud});
      expect(client.consents, isEmpty);

      client.failAll = null;
      client.calls.clear();
      await store.flushPending();

      // 中間改過幾次都只送最後一次（同意）。
      expect(client.calls, ['consent:cloud_photo_critique:true']);
      expect(store.pending, isEmpty);
    });

    test('待送存在本機：App 重開後 start() 補送', () async {
      client.failAll = const ApiException(503);
      makeStore().setGranted(cloud, true, notice: notice);
      await settle();
      expect(prefs.getStringList(SyncedConsentStore.pendingKey), [
        'cloud_photo_critique',
      ]);

      client.failAll = null;
      final restarted = makeStore();
      await restarted.start();

      expect(client.consents, hasLength(1));
      expect(restarted.pending, isEmpty);
      expect(restarted.isGranted(cloud), isTrue);
    });

    test('被伺服器明確拒絕（422）的不再重送', () async {
      final store = makeStore();
      client.failNext = const ApiException(422, 'validation_error');
      store.setGranted(cloud, true, notice: notice);
      await settle();

      expect(store.pending, isEmpty);
      expect(store.isGranted(cloud), isTrue); // 本機仍為準
    });

    test('沒有畫面說明的同意不送（無法舉證），撤回照送', () async {
      final store = makeStore();
      store.setGranted(cloud, true);
      await settle();
      expect(client.calls, isEmpty);
      expect(store.pending, isEmpty);

      store.setGranted(cloud, false);
      await settle();
      expect(client.calls, ['withdraw:cloud_photo_critique']);
    });

    test('clear()：清掉本機紀錄與待送，不送撤回', () async {
      final store = makeStore();
      client.failAll = const ApiException(null);
      store.setGranted(cloud, true, notice: notice);
      await settle();
      client.failAll = null;
      client.calls.clear();

      store.clear();
      await settle();

      expect(store.recordOf(cloud), isNull);
      expect(store.isGranted(cloud), cloud.defaultGranted);
      expect(store.pending, isEmpty);
      expect(prefs.getString(SharedPrefsConsentStore.keyFor(cloud)), isNull);
      expect(client.calls, isEmpty);
    });
  });

  test('登入時把目前的本機決定送上去；登出清掉待送', () async {
    final store = makeStore();
    store.setGranted(cloud, true, notice: notice);
    store.setGranted(coach, false);
    await settle();
    expect(client.calls, isEmpty);

    auth.signIn('token');
    await settle();
    expect(client.calls, ['consent:cloud_photo_critique:true']);

    client.failAll = const ApiException(null);
    store.setGranted(cloud, false);
    await settle();
    expect(store.pending, {cloud});

    auth.signOut();
    await settle();
    expect(store.pending, isEmpty);
    expect(store.isGranted(cloud), isFalse); // 本機決定保留
  });

  test('變更會通知監聽者', () async {
    final store = makeStore();
    var notified = 0;
    store.addListener(() => notified++);
    store.setGranted(cloud, true, notice: notice);
    store.clear();
    expect(notified, 2);
  });
}
