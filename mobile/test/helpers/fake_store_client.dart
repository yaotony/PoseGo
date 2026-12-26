import 'dart:async';

import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/membership/membership_api.dart';
import 'package:posego/core/membership/membership_gate.dart';
import 'package:posego/core/membership/membership_status.dart';
import 'package:posego/core/membership/store_client.dart';

/// 測試用商店：可控制商品清單、手動送出購買事件，並記錄 buy／restore／complete 次數。
class StubStoreClient implements StoreClient {
  StubStoreClient({
    List<StoreProduct>? catalog,
    this.productsCompleter,
    this.productsError,
  }) : catalog = catalog ?? defaultCatalog();

  static List<StoreProduct> defaultCatalog({bool? introEligible = true}) => [
    StoreProduct(
      id: 'posego.yearly',
      plan: MembershipPlan.yearly,
      price: 'NT\$990',
      rawPrice: 990,
      currencyCode: 'TWD',
      introOfferEligible: introEligible,
    ),
    const StoreProduct(
      id: 'posego.monthly',
      plan: MembershipPlan.monthly,
      price: 'NT\$150',
      rawPrice: 150,
      currencyCode: 'TWD',
    ),
  ];

  List<StoreProduct> catalog;

  /// 設定後 [products] 要等它完成才回傳（測試載入中的骨架）。
  Completer<List<StoreProduct>>? productsCompleter;
  Object? productsError;

  final _controller = StreamController<List<StorePurchase>>.broadcast();

  int buyCalls = 0;
  int restoreCalls = 0;
  final completed = <StorePurchase>[];
  StoreProduct? lastBought;

  /// [restore] 被呼叫時要重送的交易。
  List<StorePurchase> restoreWith = const [];

  @override
  Future<List<StoreProduct>> products(Set<String> ids) {
    final error = productsError;
    if (error != null) return Future.error(error);
    final completer = productsCompleter;
    if (completer != null) return completer.future;
    return Future.value(catalog);
  }

  @override
  Future<void> buy(StoreProduct product) async {
    buyCalls++;
    lastBought = product;
  }

  @override
  Future<void> restore() async {
    restoreCalls++;
    if (restoreWith.isNotEmpty) _controller.add(restoreWith);
  }

  @override
  Stream<List<StorePurchase>> get purchaseStream => _controller.stream;

  @override
  Future<void> complete(StorePurchase purchase) async =>
      completed.add(purchase);

  /// 模擬商店推送交易。
  void emit(List<StorePurchase> purchases) => _controller.add(purchases);

  Future<void> close() => _controller.close();
}

/// 一筆已付款的交易。
StorePurchase fakePurchase({
  String productId = 'posego.yearly',
  StorePurchaseStatus status = StorePurchaseStatus.purchased,
  String receipt = 'jws-receipt',
  bool pendingComplete = true,
}) => StorePurchase(
  productId: productId,
  status: status,
  verificationData: receipt,
  pendingComplete: pendingComplete,
);

/// 假的會員 API：記錄呼叫，回傳 [status]，或丟出 [error]。
class FakeMembershipApi implements MembershipApi {
  FakeMembershipApi({this.status, this.error});

  MembershipStatus? status;
  Object? error;
  int fetchCalls = 0;
  final verifyCalls = <({String platform, String productId, String receipt})>[];

  @override
  Future<MembershipStatus> fetchMembership() async {
    fetchCalls++;
    final e = error;
    if (e != null) throw e;
    return status ?? MembershipStatus.free;
  }

  @override
  Future<MembershipStatus> verifySubscription({
    required String platform,
    required String productId,
    required String receipt,
  }) async {
    verifyCalls.add((
      platform: platform,
      productId: productId,
      receipt: receipt,
    ));
    final e = error;
    if (e != null) throw e;
    return status ?? MembershipStatus.free;
  }
}

/// 有效的年訂閱狀態（到期日在未來）。
MembershipStatus activeYearly({DateTime? expiresAt}) => MembershipStatus(
  active: true,
  plan: MembershipPlan.yearly,
  expiresAt: expiresAt ?? DateTime.now().toUtc().add(const Duration(days: 300)),
  platform: 'apple',
);

/// 免費的閘門（沒有訂閱）。測試閘門與訂閱頁時明確傳入。
MembershipGate freeMembershipGate({
  MembershipApi? api,
  AuthSession? auth,
  MembershipCache? cache,
  DateTime Function()? now,
}) => MembershipGate(
  cache: cache ?? InMemoryMembershipCache(),
  api: api,
  auth: auth ?? InMemoryAuthSession(),
  now: now,
);
