import 'package:flutter/widgets.dart';

import '../camera/camera_permission.dart';
import '../camera/camera_service.dart';
import '../camera/plugin_camera_service.dart';
import '../capture/capture_onboarding_store.dart';
import '../pose/pose_estimator.dart';

/// App 依賴的服務集合。
///
/// 以 [AppServicesScope] 注入到 widget tree；畫面只依賴介面，測試以 stub 替換。
class AppServices {
  AppServices({
    required this.camera,
    required this.poseEstimator,
    required this.cameraPermission,
    CaptureOnboardingStore? captureOnboarding,
  }) : captureOnboarding =
           captureOnboarding ?? InMemoryCaptureOnboardingStore();

  /// App 使用的組合：相機走 camera 套件，權限走 permission_handler，
  /// 姿勢辨識仍是 stub（MediaPipe 在後續 issue 接上）。
  factory AppServices.shell() {
    const permission = PermissionHandlerCameraGateway();
    return AppServices(
      camera: PluginCameraService(permission: permission),
      poseEstimator: StubPoseEstimator(),
      cameraPermission: permission,
    );
  }

  final CameraService camera;
  final PoseEstimator poseEstimator;
  final CameraPermissionGateway cameraPermission;

  /// 是否走完過腳架拍攝 onboarding。
  final CaptureOnboardingStore captureOnboarding;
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
