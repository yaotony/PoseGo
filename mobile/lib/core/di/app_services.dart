import 'package:flutter/widgets.dart';

import '../../shared/poses/pose_catalog.dart';
import '../camera/camera_permission.dart';
import '../camera/camera_service.dart';
import '../capture/capture_onboarding_store.dart';
import '../collection/pose_collection_store.dart';
import '../pose/pose_estimator.dart';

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
  }) : captureOnboarding =
           captureOnboarding ?? InMemoryCaptureOnboardingStore(),
       poseCollection = poseCollection ?? InMemoryPoseCollectionStore();

  /// App shell 使用的組合：相機與姿勢辨識都是 stub，權限走 permission_handler。
  /// 相機預覽暫用合成的海邊示範照當 placeholder，接上相機套件後換掉。
  factory AppServices.shell({PoseCollectionStore? poseCollection}) =>
      AppServices(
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
      );

  final CameraService camera;
  final PoseEstimator poseEstimator;
  final CameraPermissionGateway cameraPermission;

  /// 是否走完過腳架拍攝 onboarding。
  final CaptureOnboardingStore captureOnboarding;

  /// 姿勢收藏與最近開啟（本機儲存）。
  final PoseCollectionStore poseCollection;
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
