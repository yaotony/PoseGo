import 'membership_status.dart';

/// 會員 API（`GET /api/v1/subscriptions/me`、`POST /api/v1/subscriptions/verify`）。
///
/// 與 `PoseGoApiClient` 分開，免得既有的假實作都要跟著改。
abstract class MembershipApi {
  /// 目前登入帳號的會員狀態。
  Future<MembershipStatus> fetchMembership();

  /// 把商店收據交給伺服器驗證，回傳驗證後的會員狀態。
  ///
  /// [platform] 是 `apple` 或 `google`；[receipt] 是 StoreKit 2 的交易 JWS 或 Google 的
  /// purchase token。收據只送出，不存、不寫 log。
  /// 收據被拒回 422（`ApiException.statusCode`），已綁其他帳號回 409。
  Future<MembershipStatus> verifySubscription({
    required String platform,
    required String productId,
    required String receipt,
  });
}
