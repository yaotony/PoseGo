import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';

import 'membership_config.dart';
import 'membership_status.dart';
import 'store_client.dart';

/// 以 `in_app_purchase` 實作的 [StoreClient]。這個檔案以外不應該 import 該套件。
///
/// iOS 走 StoreKit 2（套件預設），`serverVerificationData` 就是交易的 JWS；
/// Android 走 Google Play Billing，`serverVerificationData` 是 purchase token。
class InAppPurchaseStoreClient implements StoreClient {
  InAppPurchaseStoreClient({InAppPurchase? iap})
    : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    if (!await _iap.isAvailable()) throw StateError('商店不可用');
    final response = await _iap.queryProductDetails(ids);
    if (response.error != null) {
      throw StateError('查詢商品失敗：${response.error!.code}');
    }
    final byId = <String, List<ProductDetails>>{};
    for (final d in response.productDetails) {
      byId.putIfAbsent(d.id, () => []).add(d);
    }
    final result = <StoreProduct>[];
    for (final entry in byId.entries) {
      final plan = _planFor(entry.key);
      if (plan == null) continue;
      result.add(await _toProduct(entry.key, plan, entry.value));
    }
    return result;
  }

  static MembershipPlan? _planFor(String id) {
    if (id == MembershipConfig.yearlyProductId) return MembershipPlan.yearly;
    if (id == MembershipConfig.monthlyProductId) return MembershipPlan.monthly;
    return null;
  }

  Future<StoreProduct> _toProduct(
    String id,
    MembershipPlan plan,
    List<ProductDetails> details,
  ) async {
    final android = details.whereType<GooglePlayProductDetails>().toList();
    if (android.isNotEmpty) return _androidProduct(id, plan, android);
    final first = details.first;
    bool? eligible;
    try {
      final platform = InAppPurchasePlatform.instance;
      if (platform is InAppPurchaseStoreKitPlatform) {
        eligible = await platform.isIntroductoryOfferEligible(id);
      }
    } on Object {
      // 查不到資格就當作不知道（畫面照常顯示試用字樣，實際資格以商店購買畫面為準）。
      eligible = null;
    }
    return StoreProduct(
      id: id,
      plan: plan,
      price: first.price,
      rawPrice: first.rawPrice,
      currencyCode: first.currencyCode,
      introOfferEligible: eligible,
      handle: first,
    );
  }

  /// Android 訂閱的每個 offer 都是一筆 [GooglePlayProductDetails]：
  /// 有免費試用階段（價格 0）的 offer 用來購買，顯示價格一律取該 offer 最後一個
  /// pricing phase（循環價格），不會把 0 元試用價當成方案價格。
  StoreProduct _androidProduct(
    String id,
    MembershipPlan plan,
    List<GooglePlayProductDetails> details,
  ) {
    List<PricingPhaseWrapper> phasesOf(GooglePlayProductDetails d) =>
        d
            .productDetails
            .subscriptionOfferDetails?[d.subscriptionIndex ?? 0]
            .pricingPhases ??
        const [];
    final trial = details
        .where((d) => phasesOf(d).any((p) => p.priceAmountMicros == 0))
        .firstOrNull;
    final chosen = trial ?? details.first;
    final phases = phasesOf(chosen);
    final recurring = phases.isEmpty ? null : phases.last;
    return StoreProduct(
      id: id,
      plan: plan,
      price: recurring?.formattedPrice ?? chosen.price,
      rawPrice: recurring == null
          ? chosen.rawPrice
          : recurring.priceAmountMicros / 1000000.0,
      currencyCode: recurring?.priceCurrencyCode ?? chosen.currencyCode,
      introOfferEligible: trial != null,
      handle: chosen,
    );
  }

  @override
  Future<void> buy(StoreProduct product) async {
    final details = product.handle;
    if (details is! ProductDetails) throw StateError('缺少商品資料');
    final PurchaseParam param;
    if (details is GooglePlayProductDetails) {
      final offers = details.productDetails.subscriptionOfferDetails;
      param = GooglePlayPurchaseParam(
        productDetails: details,
        offerToken: offers?[details.subscriptionIndex ?? 0].offerIdToken,
      );
    } else {
      param = PurchaseParam(productDetails: details);
    }
    // 訂閱也走 buyNonConsumable（套件的訂閱購買方式）。
    final started = await _iap.buyNonConsumable(purchaseParam: param);
    if (!started) throw StateError('無法開始購買');
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Stream<List<StorePurchase>> get purchaseStream =>
      _iap.purchaseStream.map((list) => [for (final d in list) _toPurchase(d)]);

  StorePurchase _toPurchase(PurchaseDetails d) => StorePurchase(
    productId: d.productID,
    status: switch (d.status) {
      PurchaseStatus.pending => StorePurchaseStatus.pending,
      PurchaseStatus.purchased => StorePurchaseStatus.purchased,
      PurchaseStatus.restored => StorePurchaseStatus.restored,
      PurchaseStatus.canceled => StorePurchaseStatus.canceled,
      PurchaseStatus.error => StorePurchaseStatus.error,
    },
    verificationData: d.verificationData.serverVerificationData,
    pendingComplete: d.pendingCompletePurchase,
    handle: d,
  );

  @override
  Future<void> complete(StorePurchase purchase) async {
    final handle = purchase.handle;
    if (handle is PurchaseDetails) await _iap.completePurchase(handle);
  }
}
