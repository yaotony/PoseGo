import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/membership/membership_gate.dart';
import 'package:posego/core/membership/membership_status.dart';

import '../../helpers/fake_store_client.dart';

void main() {
  final t0 = DateTime.utc(2027, 1, 1);

  test('啟動時讀本機快取，來源是 cache', () {
    final cache = InMemoryMembershipCache(
      activeYearly(expiresAt: t0.add(const Duration(days: 30))),
    );
    final gate = MembershipGate(
      cache: cache,
      auth: InMemoryAuthSession(),
      now: () => t0,
    );
    expect(gate.isMember, isTrue);
    expect(gate.value.source, MembershipSource.cache);
    expect(gate.value.plan, MembershipPlan.yearly);
  });

  test('沒有快取就是免費', () {
    final gate = freeMembershipGate();
    expect(gate.isMember, isFalse);
    expect(gate.value.source, MembershipSource.none);
  });

  test('登入後 refresh 會更新狀態並寫入快取', () async {
    final auth = InMemoryAuthSession();
    final cache = InMemoryMembershipCache();
    final api = FakeMembershipApi(
      status: activeYearly(expiresAt: t0.add(const Duration(days: 10))),
    );
    final gate = MembershipGate(
      cache: cache,
      api: api,
      auth: auth,
      now: () => t0,
    )..start();
    expect(api.fetchCalls, 0);

    auth.signIn('token');
    await Future<void>.delayed(Duration.zero);

    expect(api.fetchCalls, 1);
    expect(gate.isMember, isTrue);
    expect(gate.value.source, MembershipSource.server);
    expect(cache.load()?.active, isTrue);
  });

  test('啟動時已登入就更新一次', () async {
    final api = FakeMembershipApi(status: activeYearly());
    final gate = MembershipGate(
      cache: InMemoryMembershipCache(),
      api: api,
      auth: InMemoryAuthSession(token: 't'),
    )..start();
    await Future<void>.delayed(Duration.zero);
    expect(gate.isMember, isTrue);
  });

  test('離線或伺服器錯誤時沿用快取', () async {
    final cache = InMemoryMembershipCache(
      activeYearly(expiresAt: t0.add(const Duration(days: 30))),
    );
    final api = FakeMembershipApi(error: const ApiException(null, 'timeout'));
    final gate = MembershipGate(
      cache: cache,
      api: api,
      auth: InMemoryAuthSession(token: 't'),
      now: () => t0,
    );
    await gate.refresh();
    expect(api.fetchCalls, 1);
    expect(gate.isMember, isTrue);
    expect(gate.value.source, MembershipSource.cache);
  });

  test('未登入不呼叫 API', () async {
    final api = FakeMembershipApi();
    final gate = MembershipGate(
      cache: InMemoryMembershipCache(),
      api: api,
      auth: InMemoryAuthSession(),
    );
    await gate.refresh();
    expect(api.fetchCalls, 0);
  });

  test('到期日加 72 小時還沒更新就鎖住', () {
    var now = t0;
    final expires = t0.add(const Duration(days: 1));
    final gate = MembershipGate(
      cache: InMemoryMembershipCache(activeYearly(expiresAt: expires)),
      auth: InMemoryAuthSession(),
      now: () => now,
    );
    now = expires.add(const Duration(hours: 71));
    expect(gate.isMember, isTrue);
    now = expires.add(const Duration(hours: 73));
    expect(gate.isMember, isFalse);
  });

  test('伺服器回報已過期（active=false）就是免費', () {
    final gate = MembershipGate(
      cache: InMemoryMembershipCache(),
      auth: InMemoryAuthSession(),
    )..applyServerStatus(const MembershipStatus(active: false));
    expect(gate.isMember, isFalse);
  });

  test('登出會回到免費並清除快取', () async {
    final auth = InMemoryAuthSession(token: 't');
    final cache = InMemoryMembershipCache();
    final gate = MembershipGate(
      cache: cache,
      api: FakeMembershipApi(status: activeYearly()),
      auth: auth,
    )..start();
    await Future<void>.delayed(Duration.zero);
    expect(gate.isMember, isTrue);
    var notified = 0;
    gate.addListener(() => notified++);

    auth.signOut();

    expect(gate.isMember, isFalse);
    expect(cache.load(), isNull);
    expect(notified, 1);
  });

  test('refresh 等待期間登出，結果會被丟掉', () async {
    final auth = InMemoryAuthSession(token: 't');
    final cache = InMemoryMembershipCache();
    final gate = MembershipGate(
      cache: cache,
      api: FakeMembershipApi(status: activeYearly()),
      auth: auth,
    );
    final pending = gate.refresh();
    auth.signOut();
    await pending;
    expect(gate.isMember, isFalse);
    expect(cache.load(), isNull);
  });

  test('八項功能都只給會員', () {
    final free = freeMembershipGate();
    final member = MembershipGate.member();
    for (final feature in MembershipFeature.values) {
      expect(free.isUnlocked(feature), isFalse, reason: '$feature');
      expect(member.isUnlocked(feature), isTrue, reason: '$feature');
    }
    expect(MembershipFeature.values, hasLength(8));
  });

  test('狀態 JSON 往返', () {
    final status = activeYearly(expiresAt: t0);
    final decoded = MembershipStatus.fromJson(status.toJson());
    expect(decoded.active, isTrue);
    expect(decoded.plan, MembershipPlan.yearly);
    expect(decoded.expiresAt, t0);
    expect(decoded.platform, 'apple');
    expect(
      () => MembershipStatus.fromJson(const {'active': 'yes'}),
      throwsFormatException,
    );
  });
}
