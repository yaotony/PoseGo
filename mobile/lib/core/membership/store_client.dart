import 'membership_status.dart';

/// 商店上的一個訂閱方案（自己定義型別，不讓 in_app_purchase 的型別外漏）。
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.plan,
    required this.price,
    required this.rawPrice,
    required this.currencyCode,
    this.introOfferEligible,
    this.handle,
  });

  final String id;
  final MembershipPlan plan;

  /// 商店回傳的在地化價格字串，直接顯示，不自己組。
  final String price;
  final double rawPrice;
  final String currencyCode;

  /// 是否有資格享有免費試用；null 代表不知道（顯示時當作有）。
  final bool? introOfferEligible;

  /// 給 [StoreClient.buy] 用的不透明資料（正式實作放商店的商品物件）。
  final Object? handle;
}

enum StorePurchaseStatus { pending, purchased, restored, canceled, error }

/// 商店推送的一筆交易。
class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.status,
    required this.verificationData,
    this.pendingComplete = false,
    this.handle,
  });

  final String productId;
  final StorePurchaseStatus status;

  /// iOS 是 StoreKit 2 的交易 JWS，Android 是 purchase token。視同憑證：不存、不寫 log。
  final String verificationData;

  /// 為 true 時一定要呼叫 [StoreClient.complete]（Android 會 acknowledge；
  /// 3 天內沒 acknowledge，Google 會自動退款）。
  final bool pendingComplete;

  final Object? handle;
}

/// 商店（App Store／Google Play）的抽象，畫面與購買流程只依賴它。
abstract class StoreClient {
  /// 查詢商品。查不到或商店不可用時丟例外。
  Future<List<StoreProduct>> products(Set<String> ids);

  /// 開始購買（結果從 [purchaseStream] 回來）。
  Future<void> buy(StoreProduct product);

  /// 請商店重送已購買的交易（結果從 [purchaseStream] 回來）。
  Future<void> restore();

  Stream<List<StorePurchase>> get purchaseStream;

  /// 告知商店這筆交易已處理完。
  Future<void> complete(StorePurchase purchase);
}

/// 沒有設定商品 id（或商店不可用）時使用：查詢商品直接失敗，訂閱頁顯示「暫時無法取得方案」。
class UnavailableStoreClient implements StoreClient {
  const UnavailableStoreClient();

  @override
  Future<List<StoreProduct>> products(Set<String> ids) =>
      Future.error(StateError('商店未設定'));

  @override
  Future<void> buy(StoreProduct product) => Future.error(StateError('商店未設定'));

  @override
  Future<void> restore() async {}

  @override
  Stream<List<StorePurchase>> get purchaseStream => const Stream.empty();

  @override
  Future<void> complete(StorePurchase purchase) async {}
}
