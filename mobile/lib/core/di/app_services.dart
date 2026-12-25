import 'package:flutter/widgets.dart';

import '../../shared/poses/pose_catalog.dart';
import '../auth/auth_session.dart';
import '../camera/camera_permission.dart';
import '../camera/camera_service.dart';
import '../capture/capture_onboarding_store.dart';
import '../collection/pose_collection_store.dart';
import '../pose/pose_estimator.dart';
import '../sync/capture_session_recorder.dart';

/// App 依賴的服務集合。
///
/// 以 [AppServicesScope] 注入到 widget tree；正式實作（相機套件、MediaPipe）
/// 在後續 issue 換掉這裡的 stub，畫面程式碼不用改。
class AppServices {
  AppServices({
    required this.camera,
    required this.poseEstimator,
    required this.cameraPermission,
    CaptureOnboardingStore? captureOnboarding,
    PoseCollectionStore? poseCollection,
    AuthSession? auth,
    CaptureSessionRecorder? captureSessions,
  }) : captureOnboarding =
           captureOnboarding ?? InMemoryCaptureOnboardingStore(),
       poseCollection = poseCollection ?? InMemoryPoseCollectionStore(),
       auth = auth ?? InMemoryAuthSession(),
       captureSessions = captureSessions ?? const NoopCaptureSessionRecorder();

  /// App shell 使用的組合：相機與姿勢辨識都是 stub，權限走 permission_handler。
  /// 相機預覽暫用合成的海邊示範照當 placeholder，接上相機套件後換掉。
  factory AppServices.shell({
    PoseCollectionStore? poseCollection,
    AuthSession? auth,
    CaptureSessionRecorder? captureSessions,
  }) => AppServices(
    camera: StubCameraService(
      previewBuilder: (context) => Image.asset(
        PoseCatalog.defaultPose.imageAsset,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      ),
    ),
    poseEstimator: StubPoseEstimator(),
    cameraPermission: const PermissionHandlerCameraGateway(),
    poseCollection: poseCollection,
    auth: auth,
    captureSessions: captureSessions,
  );

  final CameraService camera;
  final PoseEstimator poseEstimator;
  final CameraPermissionGateway cameraPermission;

  /// 是否走完過腳架拍攝 onboarding。
  final CaptureOnboardingStore captureOnboarding;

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
