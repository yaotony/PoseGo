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
  static const compositionGuide = '/guide/composition';

  static String poseDetail(String id) => '/pose/${Uri.encodeComponent(id)}';

  /// 姿勢 id 的 query 參數名稱（拍攝流程的三個畫面共用）。
  static const poseQuery = 'pose';

  /// 腳架拍攝畫面；[poseId] 為要對齊的姿勢，未提供時用預設示範姿勢。
  static String captureSessionFor(String? poseId) =>
      _withPose(captureSession, poseId);

  /// 腳架拍攝 onboarding；走完後把 [poseId] 帶到拍攝畫面。
  static String captureOnboardingFor(String? poseId) =>
      _withPose(captureOnboarding, poseId);

  /// 相機權限說明；允許後把 [poseId] 帶到拍攝畫面。
  static String capturePermissionFor(String? poseId) =>
      _withPose(capturePermission, poseId);

  static String _withPose(String path, String? poseId) => poseId == null
      ? path
      : Uri(path: path, queryParameters: {poseQuery: poseId}).toString();
}
