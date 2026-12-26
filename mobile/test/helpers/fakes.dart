import 'package:posego/core/accessibility/accessibility_settings.dart';
import 'package:posego/core/api/pose_api_client.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/account_profile.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/auth/sign_in_provider.dart';
import 'package:posego/core/camera/camera_lens.dart';
import 'package:posego/core/camera/camera_permission.dart';
import 'package:posego/core/camera/camera_service.dart';
import 'package:posego/core/about/about_info.dart';
import 'package:posego/core/collection/pose_collection_store.dart';
import 'package:posego/core/capture/composition_guide_settings.dart';
import 'package:posego/core/capture/gallery_access.dart';
import 'package:posego/core/accessibility/capture_feedback.dart';
import 'package:posego/core/capture/capture_settings.dart';
import 'package:posego/core/capture/group_chant.dart';
import 'package:posego/core/capture/photo_metadata.dart';
import 'package:posego/core/capture/photo_store.dart';
import 'package:posego/core/consent/consent_store.dart';
import 'package:posego/core/di/app_services.dart';
import 'package:posego/core/membership/membership_gate.dart';
import 'package:posego/core/membership/membership_purchases.dart';
import 'package:posego/core/membership/store_client.dart';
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
  PhotoStore? photoStore,
  GalleryAccess? galleryAccess,
  PoseCollectionStore? poseCollection,
  AccessibilitySettings? accessibility,
  PhotoMetadataWriter? photoMetadata,
  LocationProvider? location,
  CaptureSettings? captureSettings,
  ChantSettings? chantSettings,
  GroupChantStore? groupChants,
  VoiceSpeaker? voiceSpeaker,
  AuthSession? auth,
  SignInProvider? signInProvider,
  AccountProfile? accountProfile,
  CaptureSessionRecorder? captureSessions,
  PoseApiClient? poseApi,
  ConsentStore? consent,
  PoseGoApiClient? apiClient,
  UrlOpener? openUrl,
  MembershipGate? membership,
  StoreClient? store,
  MembershipPurchases? purchases,
  CompositionGuideSettings? compositionGuide,
}) => AppServices(
  camera: camera ?? StubCameraService(),
  poseEstimator: StubPoseEstimator(),
  cameraPermission: gateway ?? FakeCameraPermissionGateway(),
  photoStore: photoStore,
  galleryAccess: galleryAccess,
  poseCollection: poseCollection ?? InMemoryPoseCollectionStore(),
  accessibility: accessibility,
  photoMetadata: photoMetadata,
  location: location,
  captureSettings: captureSettings,
  chantSettings: chantSettings,
  groupChants: groupChants,
  voiceSpeaker: voiceSpeaker,
  auth: auth,
  signInProvider: signInProvider,
  accountProfile: accountProfile,
  captureSessions: captureSessions,
  poseApi: poseApi,
  // 預設已同意裝置端辨識，拍攝畫面測試不會被同意畫面擋住。
  consent: consent ?? grantedConsentStore(),
  apiClient: apiClient,
  openUrl: openUrl,
  // 預設是會員：圖鑑、構圖、連拍等既有測試不會被閘門擋住；
  // 閘門相關測試要明確傳入免費的 gate（見 freeMembershipGate）。
  membership: membership ?? MembershipGate.member(),
  store: store,
  purchases: purchases,
  compositionGuide: compositionGuide,
);

/// 已在同意畫面同意裝置端姿勢辨識的記憶體儲存。
InMemoryConsentStore grantedConsentStore() => InMemoryConsentStore()
  ..setGranted(
    ConsentPurpose.onDeviceLiveCoach,
    true,
    source: ConsentSource.prompt,
  )
  // 照片寫入位置已在第一次拍照時回答過「先不要」，拍攝畫面測試不會跳出詢問（#87）。
  ..setGranted(
    ConsentPurpose.photoLocation,
    false,
    source: ConsentSource.prompt,
  );

/// 每次拍照回傳不同路徑的假相機，記錄 [capture] 被呼叫幾次、倒數有沒有被取消。
///
/// 路徑是不存在的檔案，檢視頁會顯示替代文字，適合不碰檔案系統的 widget test。
class PhotoCameraService extends StubCameraService {
  PhotoCameraService({super.tick = const Duration(seconds: 1)});

  int captureCalls = 0;
  int photosTaken = 0;

  @override
  Future<List<CapturedPhoto>> capture({int burstCount = 1}) async {
    captureCalls++;
    final now = DateTime.now().toUtc();
    return [
      for (var i = 0; i < burstCount; i++)
        CapturedPhoto(
          id: 'shot-${++photosTaken}',
          capturedAt: now,
          filePath: '/nonexistent/posego-test/shot-$photosTaken.jpg',
        ),
    ];
  }
}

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
