/// 訂閱相關的建置設定（`--dart-define`）與固定網址。
abstract final class MembershipConfig {
  /// 年訂閱的商品 id（App Store Connect／Play Console 建立的 product id）。
  static const yearlyProductId = String.fromEnvironment('POSEGO_IAP_YEARLY');

  /// 月訂閱的商品 id。
  static const monthlyProductId = String.fromEnvironment('POSEGO_IAP_MONTHLY');

  /// 《會員協議》與《自動續費協議》的網址。內容待 owner／法務提供（見 docs/MEMBERSHIP_TERMS.md）。
  static const termsUrl = String.fromEnvironment(
    'POSEGO_MEMBERSHIP_TERMS_URL',
    defaultValue:
        'https://github.com/yaotony/PoseGo/blob/main/docs/MEMBERSHIP_TERMS.md',
  );

  static const appleManageUrl = 'https://apps.apple.com/account/subscriptions';
  static const googleManageUrl =
      'https://play.google.com/store/account/subscriptions';

  /// 兩個商品 id 都有設定才算設好；否則訂閱頁顯示「暫時無法取得方案」。
  static bool get configured =>
      yearlyProductId.isNotEmpty && monthlyProductId.isNotEmpty;

  static Set<String> get productIds => {
    ...[yearlyProductId, monthlyProductId],
  };
}
