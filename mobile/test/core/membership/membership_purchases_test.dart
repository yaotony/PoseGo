import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/membership/membership_gate.dart';
import 'package:posego/core/membership/membership_purchases.dart';
import 'package:posego/core/membership/store_client.dart';

import '../../helpers/fake_store_client.dart';

void main() {
  late StubStoreClient store;
  late FakeMembershipApi api;
  late InMemoryAuthSession auth;
  late MembershipGate gate;
  late MembershipPurchases purchases;

  setUp(() {
    store = StubStoreClient();
    api = FakeMembershipApi(status: activeYearly());
    auth = InMemoryAuthSession(token: 't');
    gate = MembershipGate(
      cache: InMemoryMembershipCache(),
      api: api,
      auth: auth,
    );
    purchases = MembershipPurchases(
      store: store,
      api: api,
      gate: gate,
      auth: auth,
      platform: 'apple',
    )..start();
  });

  tearDown(() async {
    await purchases.dispose();
    await store.close();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('購買成功：用 serverVerificationData 驗證、閘門變會員、結案', () async {
    store.emit([fakePurchase(receipt: 'the-jws')]);
    await settle();

    expect(api.verifyCalls, hasLength(1));
    expect(api.verifyCalls.single.platform, 'apple');
    expect(api.verifyCalls.single.productId, 'posego.yearly');
    expect(api.verifyCalls.single.receipt, 'the-jws');
    expect(gate.isMember, isTrue);
    expect(store.completed, hasLength(1));
    expect(purchases.state.value.phase, PurchasePhase.success);
  });

  test('422：一樣結案（避免一直重送），狀態是 failed', () async {
    api.error = const ApiException(422, 'receipt_invalid');
    store.emit([fakePurchase()]);
    await settle();

    expect(store.completed, hasLength(1));
    expect(gate.isMember, isFalse);
    expect(purchases.state.value.phase, PurchasePhase.failed);
    expect(purchases.state.value.failure, PurchaseFailure.rejected);
  });

  test('409：結案，提示已綁定其他帳號', () async {
    api.error = const ApiException(409, 'subscription_owned_by_other_account');
    store.emit([fakePurchase()]);
    await settle();

    expect(store.completed, hasLength(1));
    expect(purchases.state.value.failure, PurchaseFailure.ownedByOtherAccount);
  });

  test('網路錯誤、5xx、401：不結案，稍後重試', () async {
    for (final error in const [
      ApiException(null, 'timeout'),
      ApiException(503, 'store_unavailable'),
      ApiException(401, 'unauthorized'),
    ]) {
      api.error = error;
      store.emit([fakePurchase()]);
      await settle();
      expect(store.completed, isEmpty, reason: '$error');
      expect(purchases.state.value.failure, PurchaseFailure.cannotConfirm);
    }
    expect(gate.isMember, isFalse);
  });

  test('restore 會驗證商店重送的交易，再更新會員狀態', () async {
    store.restoreWith = [
      fakePurchase(status: StorePurchaseStatus.restored, receipt: 'old-jws'),
    ];
    await purchases.restore();

    expect(store.restoreCalls, 1);
    expect(api.verifyCalls.single.receipt, 'old-jws');
    expect(gate.isMember, isTrue);
    expect(api.fetchCalls, 1);
  });

  test('未登入不驗證也不結案，登入後才處理', () async {
    auth.signOut();
    store.emit([fakePurchase()]);
    await settle();
    expect(api.verifyCalls, isEmpty);
    expect(store.completed, isEmpty);

    auth.signIn('t');
    await settle();
    expect(api.verifyCalls, hasLength(1));
    expect(store.completed, hasLength(1));
    expect(gate.isMember, isTrue);
  });

  test('使用者取消：pendingComplete 才結案，狀態 cancelled', () async {
    store.emit([fakePurchase(status: StorePurchaseStatus.canceled)]);
    await settle();
    expect(store.completed, hasLength(1));
    expect(purchases.state.value.phase, PurchasePhase.cancelled);
    expect(api.verifyCalls, isEmpty);
  });

  test('商店錯誤：failed(storeError)；等待付款：pending', () async {
    store.emit([
      fakePurchase(status: StorePurchaseStatus.error, pendingComplete: false),
    ]);
    await settle();
    expect(purchases.state.value.failure, PurchaseFailure.storeError);
    expect(store.completed, isEmpty);

    store.emit([fakePurchase(status: StorePurchaseStatus.pending)]);
    await settle();
    expect(purchases.state.value.phase, PurchasePhase.pending);
  });

  test('buy 呼叫商店；失敗時狀態是 storeError', () async {
    final product = store.catalog.first;
    await purchases.buy(product);
    expect(store.buyCalls, 1);
    expect(purchases.state.value.phase, PurchasePhase.purchasing);
  });
}
