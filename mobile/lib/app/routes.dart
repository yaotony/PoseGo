/// 路由路徑集中定義，畫面之間只用這裡的常數導頁。
abstract final class Routes {
  static const home = '/';
  static const gallery = '/gallery';
  static const poseDetailPattern = '/pose/:id';
  static const captureOnboarding = '/capture/onboarding';
  static const capturePermission = '/capture/permission';
  static const favorites = '/favorites';
  static const me = '/me';

  static String poseDetail(String id) => '/pose/${Uri.encodeComponent(id)}';
}
