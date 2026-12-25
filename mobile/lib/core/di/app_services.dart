import 'package:flutter/widgets.dart';

import '../camera/camera_permission.dart';
import '../camera/camera_service.dart';
import '../pose/pose_estimator.dart';

/// App 依賴的服務集合。
///
/// 以 [AppServicesScope] 注入到 widget tree；正式實作（相機套件、MediaPipe）
/// 在後續 issue 換掉這裡的 stub，畫面程式碼不用改。
class AppServices {
  const AppServices({
    required this.camera,
    required this.poseEstimator,
    required this.cameraPermission,
  });

  /// App shell 使用的組合：相機與姿勢辨識都是 stub，權限走 permission_handler。
  factory AppServices.shell() => AppServices(
    camera: StubCameraService(),
    poseEstimator: StubPoseEstimator(),
    cameraPermission: const PermissionHandlerCameraGateway(),
  );

  final CameraService camera;
  final PoseEstimator poseEstimator;
  final CameraPermissionGateway cameraPermission;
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
