import 'package:flutter/widgets.dart';

import '../api/pose_api_client.dart';
import '../auth/auth_session.dart';
import '../camera/camera_permission.dart';
import '../camera/camera_service.dart';
import '../camera/plugin_camera_service.dart';
import '../capture/capture_onboarding_store.dart';
import '../collection/pose_collection_store.dart';
import '../capture/gal_gallery_access.dart';
import '../capture/gallery_access.dart';
import '../capture/photo_store.dart';
import '../pose/live_coach_settings.dart';
import '../pose/mediapipe_pose_estimator.dart';
import '../pose/pose_estimator.dart';
import '../sync/capture_session_recorder.dart';

/// App 依賴的服務集合。
///
/// 以 [AppServicesScope] 注入到 widget tree；畫面只依賴介面，測試以 stub 替換。
class AppServices {
  AppServices({
    required this.camera,
    required this.poseEstimator,
    required this.cameraPermission,
    this.poseApi,
    CaptureOnboardingStore? captureOnboarding,
    LiveCoachSettings? liveCoach,
    PhotoStore? photoStore,
    GalleryAccess? galleryAccess,
    PoseCollectionStore? poseCollection,
    AuthSession? auth,
    CaptureSessionRecorder? captureSessions,
  }) : captureOnboarding =
           captureOnboarding ?? InMemoryCaptureOnboardingStore(),
       liveCoach = liveCoach ?? LiveCoachSettings(),
       photoStore = photoStore ?? InMemoryPhotoStore(),
       galleryAccess = galleryAccess ?? StubGalleryAccess(),
       poseCollection = poseCollection ?? InMemoryPoseCollectionStore(),
       auth = auth ?? InMemoryAuthSession(),
       captureSessions = captureSessions ?? const NoopCaptureSessionRecorder();

  /// App 使用的組合：相機走 camera 套件，權限走 permission_handler，
  /// 姿勢辨識走裝置端 MediaPipe（畫面取自同一個相機的 image stream）。
  factory AppServices.shell({
    PoseCollectionStore? poseCollection,
    AuthSession? auth,
    CaptureSessionRecorder? captureSessions,
    PoseApiClient? poseApi,
  }) {
    const permission = PermissionHandlerCameraGateway();
    final camera = PluginCameraService(permission: permission);
    return AppServices(
      camera: camera,
      poseEstimator: MediaPipePoseEstimator(source: camera),
      cameraPermission: permission,
      photoStore: LocalPhotoStore(),
      galleryAccess: const GalGalleryAccess(),
      poseCollection: poseCollection,
      auth: auth,
      captureSessions: captureSessions,
      poseApi: poseApi ?? HttpPoseApiClient(),
    );
  }

  final CameraService camera;
  final PoseEstimator poseEstimator;
  final CameraPermissionGateway cameraPermission;

  /// 姿勢圖鑑 API。為 null 時「雲端姿勢資料」來源無法使用（切過去會退回本機並提示）。
  final PoseApiClient? poseApi;

  /// 是否走完過腳架拍攝 onboarding。
  final CaptureOnboardingStore captureOnboarding;

  /// 即時姿勢教練的開關（關閉時不建立 MediaPipe task）。
  final LiveCoachSettings liveCoach;

  /// 拍下的照片：存在 App 私有目錄，不自動上傳。
  final PhotoStore photoStore;

  /// 把照片新增到系統相簿（使用者按下才會呼叫）。
  final GalleryAccess galleryAccess;

  /// 姿勢收藏與最近開啟。未登入只存本機；登入後收藏會與伺服器同步。
  final PoseCollectionStore poseCollection;

  /// 登入狀態與 API token 的來源（目前沒有登入畫面，開發與測試用假 token）。
  final AuthSession auth;

  /// 拍攝結束時記錄這次拍攝；上傳失敗不影響拍攝，之後補送。
  final CaptureSessionRecorder captureSessions;
}

/// 把 [AppServices] 提供給子樹。
class AppServicesScope extends InheritedWidget {
  const AppServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppServicesScope>();
    assert(scope != null, '找不到 AppServicesScope，請在 App 最外層包一層');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppServicesScope oldWidget) =>
      services != oldWidget.services;
}
