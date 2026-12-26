/// 路由路徑集中定義，畫面之間只用這裡的常數導頁。
abstract final class Routes {
  static const home = '/';
  static const gallery = '/gallery';
  static const poseDetailPattern = '/pose/:id';
  static const captureOnboarding = '/capture/onboarding';
  static const capturePermission = '/capture/permission';
  static const captureConsent = '/capture/consent';
  static const captureSession = '/capture/session';
  static const captureReview = '/capture/review';
  static const favorites = '/favorites';
  static const me = '/me';
  static const compositionGuide = '/guide/composition';
  // 我的頁改版（#93、#94）：子頁都是根 navigator 的全螢幕畫面。
  static const settings = '/me/settings';
  static const signIn = '/me/sign-in';
  static const account = '/me/account';
  static const membership = '/me/membership';
  static const myPhotos = '/me/photos';
  static const about = '/me/about';

  static String poseDetail(String id) => '/pose/${Uri.encodeComponent(id)}';

  /// 姿勢 id 的 query 參數名稱（拍攝流程的三個畫面共用）。
  static const poseQuery = 'pose';

  /// 腳架拍攝畫面；[poseId] 為要對齊的姿勢，未提供時用預設示範姿勢。
  static String captureSessionFor(String? poseId) =>
      _withPose(captureSession, poseId);

  /// 腳架拍攝 onboarding；走完後把 [poseId] 帶到拍攝畫面。
  static String captureOnboardingFor(String? poseId) =>
      _withPose(captureOnboarding, poseId);

  /// 裝置端姿勢辨識同意畫面；決定後把 [poseId] 帶到拍攝畫面。
  static String captureConsentFor(String? poseId) =>
      _withPose(captureConsent, poseId);

  /// 相機權限說明頁。[blocked] 為 true 時直接顯示「只能到設定開啟」
  /// （永久拒絕或受限制）；[poseId] 會帶到允許後的拍攝畫面。
  static String capturePermissionFor({bool blocked = false, String? poseId}) {
    final query = {'state': ?(blocked ? 'blocked' : null), poseQuery: ?poseId};
    return query.isEmpty
        ? capturePermission
        : Uri(path: capturePermission, queryParameters: query).toString();
  }

  static String _withPose(String path, String? poseId) => poseId == null
      ? path
      : Uri(path: path, queryParameters: {poseQuery: poseId}).toString();
}
