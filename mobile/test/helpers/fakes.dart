import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/camera/camera_lens.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/collection/pose_collection_store.dart';
import 'package:posego/core/consent/consent_store.dart';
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
  CameraService? camera,
  PoseCollectionStore? poseCollection,
  AuthSession? auth,
  CaptureSessionRecorder? captureSessions,
  ConsentStore? consent,
  PoseGoApiClient? apiClient,
}) => AppServices(
  camera: camera ?? StubCameraService(),
  poseEstimator: StubPoseEstimator(),
  cameraPermission: gateway ?? FakeCameraPermissionGateway(),
  poseCollection: poseCollection ?? InMemoryPoseCollectionStore(),
  auth: auth,
  captureSessions: captureSessions,
  consent: consent,
  apiClient: apiClient,
);

/// 記錄開關相機次數、可切換鏡頭的假相機（以 stub 為基礎）。
class RecordingCameraService extends StubCameraService
    implements LensSwitchable {
  RecordingCameraService({
    this.failInitialize = false,
    this.photoPath,
    this.bothLenses = true,
  });

  /// 為 true 時 initialize 丟出錯誤，模擬相機被佔用。
  bool failInitialize;

  /// 拍照回傳的檔案路徑；null 時同 stub（沒有實際檔案）。
  final String? photoPath;

  final bool bothLenses;

  int initializeCalls = 0;
  int disposeCalls = 0;
  int switchCalls = 0;
  CameraLens _lens = CameraLens.back;

  @override
  Future<void> initialize() async {
    initializeCalls++;
    if (failInitialize) throw StateError('相機被佔用');
    await super.initialize();
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await super.dispose();
  }

  @override
  Future<List<CapturedPhoto>> capture({int burstCount = 1}) async {
    final photos = await super.capture(burstCount: burstCount);
    final path = photoPath;
    if (path == null) return photos;
    return [
      for (final p in photos)
        CapturedPhoto(id: p.id, capturedAt: p.capturedAt, filePath: path),
    ];
  }

  @override
  CameraLens get lens => _lens;

  @override
  bool get canSwitchLens => bothLenses;

  @override
  Future<void> switchLens() async {
    switchCalls++;
    _lens = _lens == CameraLens.back ? CameraLens.front : CameraLens.back;
  }
}
