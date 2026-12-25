/// 路由路徑集中定義，畫面之間只用這裡的常數導頁。
abstract final class Routes {
  static const home = '/';
  static const gallery = '/gallery';
  static const poseDetailPattern = '/pose/:id';
  static const captureOnboarding = '/capture/onboarding';
  static const capturePermission = '/capture/permission';
  static const captureSession = '/capture/session';
  static const captureReview = '/capture/review';
  static const favorites = '/favorites';
  static const me = '/me';

  static String poseDetail(String id) => '/pose/${Uri.encodeComponent(id)}';

  /// 腳架拍攝畫面；[poseId] 為要對齊的姿勢，未提供時用預設示範姿勢。
  static String captureSessionFor(String? poseId) => poseId == null
      ? captureSession
      : Uri(path: captureSession, queryParameters: {'pose': poseId}).toString();

  /// 相機權限說明頁。[blocked] 為 true 時直接顯示「只能到設定開啟」
  /// （永久拒絕或受限制）；[poseId] 會帶到允許後的拍攝畫面。
  static String capturePermissionFor({bool blocked = false, String? poseId}) {
    final query = {'state': ?(blocked ? 'blocked' : null), 'pose': ?poseId};
    return query.isEmpty
        ? capturePermission
        : Uri(path: capturePermission, queryParameters: query).toString();
  }
}
