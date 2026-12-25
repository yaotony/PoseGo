import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/collection/pose_collection_store.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/core/sync/capture_session_recorder.dart';

/// 記錄呼叫次數的假權限 gateway。
class FakeCameraPermissionGateway implements CameraPermissionGateway {
  FakeCameraPermissionGateway({
    this.requestResult = CameraPermissionStatus.granted,
    this.currentStatus = CameraPermissionStatus.unknown,
  });

  CameraPermissionStatus requestResult;
  CameraPermissionStatus currentStatus;

  int statusCalls = 0;
  int requestCalls = 0;
  int openSettingsCalls = 0;

  @override
  Future<CameraPermissionStatus> status() async {
    statusCalls++;
    return currentStatus;
  }

  @override
  Future<CameraPermissionStatus> request() async {
    requestCalls++;
    currentStatus = requestResult;
    return requestResult;
  }

  @override
  Future<bool> openSettings() async {
    openSettingsCalls++;
    return true;
  }
}

AppServices fakeServices({
  FakeCameraPermissionGateway? gateway,
  PoseCollectionStore? poseCollection,
  AuthSession? auth,
  CaptureSessionRecorder? captureSessions,
}) => AppServices(
  camera: StubCameraService(),
  poseEstimator: StubPoseEstimator(),
  cameraPermission: gateway ?? FakeCameraPermissionGateway(),
  poseCollection: poseCollection ?? InMemoryPoseCollectionStore(),
  auth: auth,
  captureSessions: captureSessions,
);
