/// 路由路徑集中定義，畫面之間只用這裡的常數導頁。
abstract final class Routes {
  static const home = '/';
  static const gallery = '/gallery';
  static const poseDetailPattern = '/pose/:id';
  static const captureOnboarding = '/capture/onboarding';
  static const capturePermission = '/capture/permission';
  static const captureSession = '/capture/session';
  static const favorites = '/favorites';
  static const me = '/me';

  static String poseDetail(String id) => '/pose/${Uri.encodeComponent(id)}';

  /// 腳架拍攝畫面；[poseId] 為要對齊的姿勢，未提供時用預設示範姿勢。
  static String captureSessionFor(String? poseId) => poseId == null
      ? captureSession
      : Uri(path: captureSession, queryParameters: {'pose': poseId}).toString();
}
