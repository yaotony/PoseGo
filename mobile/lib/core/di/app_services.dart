import 'package:flutter/widgets.dart';

import '../about/about_info.dart';
import '../accessibility/accessibility_settings.dart';
import '../accessibility/capture_feedback.dart';
import '../account/account_service.dart';
import '../api/pose_api_client.dart';
import '../api/posego_api_client.dart';
import '../auth/account_profile.dart';
import '../auth/auth_session.dart';
import '../auth/sign_in_provider.dart';
import '../camera/camera_permission.dart';
import '../camera/camera_service.dart';
import '../camera/plugin_camera_service.dart';
import '../capture/capture_onboarding_store.dart';
import '../consent/consent_store.dart';
import '../membership/membership_gate.dart';
import '../membership/membership_purchases.dart';
import '../membership/store_client.dart';
import '../collection/pose_collection_store.dart';
import '../capture/gal_gallery_access.dart';
import '../capture/gallery_access.dart';
import '../capture/photo_store.dart';
import '../pose/live_coach_settings.dart';
import '../capture/capture_settings.dart';
import '../capture/group_chant.dart';
import '../capture/composition_guide_settings.dart';
import '../capture/photo_metadata.dart';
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
    CompositionGuideSettings? compositionGuide,
    CaptureSettings? captureSettings,
    ChantSettings? chantSettings,
    GroupChantStore? groupChants,
    PhotoMetadataWriter? photoMetadata,
    LocationProvider? location,
    ConsentStore? consent,
    LiveCoachSettings? liveCoach,
    AccessibilitySettings? accessibility,
    VoiceSpeaker? voiceSpeaker,
    UrlOpener? openUrl,
    PhotoStore? photoStore,
    GalleryAccess? galleryAccess,
    PoseCollectionStore? poseCollection,
    AuthSession? auth,
    SignInProvider? signInProvider,
    AccountProfile? accountProfile,
    CaptureSessionRecorder? captureSessions,
    PoseGoApiClient? apiClient,
    MembershipGate? membership,
    StoreClient? store,
    MembershipPurchases? purchases,
  }) : captureOnboarding =
           captureOnboarding ?? InMemoryCaptureOnboardingStore(),
       compositionGuide = compositionGuide ?? CompositionGuideSettings(),
       captureSettings = captureSettings ?? CaptureSettings(),
       chantSettings = chantSettings ?? ChantSettings(),
       groupChants = groupChants ?? GroupChantStore(),
       photoMetadata = photoMetadata ?? const NoopPhotoMetadataWriter(),
       location = location ?? const NoopLocationProvider(),
       consent = consent ?? liveCoach?.consent ?? InMemoryConsentStore(),
       accessibility = accessibility ?? AccessibilitySettings(),
       openUrl = openUrl ?? openExternalUrl,
       photoStore = photoStore ?? InMemoryPhotoStore(),
       galleryAccess = galleryAccess ?? StubGalleryAccess(),
       poseCollection = poseCollection ?? InMemoryPoseCollectionStore(),
       auth = auth ?? InMemoryAuthSession(),
       signInProvider = signInProvider ?? StubSignInProvider(),
       accountProfile = accountProfile ?? AccountProfile(),
       captureSessions = captureSessions ?? const NoopCaptureSessionRecorder(),
       store = store ?? const UnavailableStoreClient() {
    // 預設是免費、記憶體快取、商店不可用；main.dart 傳入正式的實作。
    this.membership =
        membership ??
        MembershipGate(cache: InMemoryMembershipCache(), auth: this.auth);
    this.purchases =
        purchases ??
        MembershipPurchases(
          store: this.store,
          api: null,
          gate: this.membership,
          auth: this.auth,
        );
    this.liveCoach = liveCoach ?? LiveCoachSettings(consent: this.consent);
    feedback = CaptureFeedback(
      settings: this.accessibility,
      speaker: voiceSpeaker ?? const SilentVoiceSpeaker(),
    );
    account = AccountService(
      auth: this.auth,
      client: apiClient,
      eraseLocalData: _eraseLocalData,
    );
  }

  /// 刪除帳號時清掉的本機資料：同意紀錄、收藏與最近開啟。未送出的拍攝紀錄在登出時清掉
  /// （`QueuedCaptureSessionRecorder`）。無障礙與拍攝教學是這支手機的設定，保留。
  Future<void> _eraseLocalData() async {
    consent.clear();
    poseCollection.clear();
  }

  /// App 使用的組合：相機走 camera 套件，權限走 permission_handler，
  /// 姿勢辨識走裝置端 MediaPipe（畫面取自同一個相機的 image stream）。
  ///
  /// [consent]、[accessibility]、[poseCollection]、[auth]、[captureSessions]
  /// 由 `main.dart` 傳入本機持久化或會同步的實作；[apiClient] 只在設定了 API 位址時才有。
  factory AppServices.shell({
    ConsentStore? consent,
    AccessibilitySettings? accessibility,
    CompositionGuideSettings? compositionGuide,
    CaptureSettings? captureSettings,
    ChantSettings? chantSettings,
    PoseCollectionStore? poseCollection,
    AuthSession? auth,
    SignInProvider? signInProvider,
    AccountProfile? accountProfile,
    CaptureSessionRecorder? captureSessions,
    PoseApiClient? poseApi,
    PoseGoApiClient? apiClient,
    MembershipGate? membership,
    StoreClient? store,
    MembershipPurchases? purchases,
    VoiceSpeaker? voiceSpeaker,
  }) {
    const permission = PermissionHandlerCameraGateway();
    final camera = PluginCameraService(permission: permission);
    return AppServices(
      camera: camera,
      poseEstimator: MediaPipePoseEstimator(source: camera),
      cameraPermission: permission,
      consent: consent,
      accessibility: accessibility,
      compositionGuide: compositionGuide,
      captureSettings: captureSettings,
      chantSettings: chantSettings,
      photoMetadata: const NativeExifMetadataWriter(),
      location: const GeolocatorLocationProvider(),
      photoStore: LocalPhotoStore(),
      galleryAccess: const GalGalleryAccess(),
      poseCollection: poseCollection,
      auth: auth,
      signInProvider: signInProvider ?? NativeSignInProvider(),
      accountProfile: accountProfile,
      captureSessions: captureSessions,
      poseApi: poseApi ?? HttpPoseApiClient(),
      apiClient: apiClient,
      membership: membership,
      store: store,
      purchases: purchases,
      voiceSpeaker: voiceSpeaker,
    );
  }

  final CameraService camera;
  final PoseEstimator poseEstimator;
  final CameraPermissionGateway cameraPermission;

  /// 姿勢圖鑑 API。為 null 時「雲端姿勢資料」來源無法使用（切過去會退回本機並提示）。
  final PoseApiClient? poseApi;

  /// 是否走完過腳架拍攝 onboarding。
  final CaptureOnboardingStore captureOnboarding;

  /// 拍攝畫面的構圖輔助模式（#83）。
  final CompositionGuideSettings compositionGuide;

  /// 倒數、連拍、格線、前鏡頭鏡像（#94）。
  final CaptureSettings captureSettings;

  /// 團體口號的開關與選擇（#102）。
  final ChantSettings chantSettings;

  /// 團體口號清單（assets/chants/chants.json，載入後快取）。
  final GroupChantStore groupChants;

  /// 照片 EXIF 寫入與定位（#87）。
  final PhotoMetadataWriter photoMetadata;
  final LocationProvider location;

  /// 同意狀態（裝置端姿勢辨識、雲端照片分析）。設定了 API 位址時是 `SyncedConsentStore`
  /// （登入後把雲端用途的同意與撤回寫到伺服器）。
  final ConsentStore consent;

  /// 即時姿勢教練的開關，即「裝置端姿勢辨識」的同意（撤回時不建立 MediaPipe task）。
  late final LiveCoachSettings liveCoach;

  /// 無障礙設定（語音提示、觸覺回饋、大字模式）。
  final AccessibilitySettings accessibility;

  /// 拍攝流程發出觸覺與語音回饋的出口，依 [accessibility] 決定要不要發。
  late final CaptureFeedback feedback;

  /// 開啟外部網址（隱私政策）。
  final UrlOpener openUrl;

  /// 拍下的照片：存在 App 私有目錄，不自動上傳。
  final PhotoStore photoStore;

  /// 把照片新增到系統相簿（使用者按下才會呼叫）。
  final GalleryAccess galleryAccess;

  /// 姿勢收藏與最近開啟。未登入只存本機；登入後收藏會與伺服器同步。
  final PoseCollectionStore poseCollection;

  /// 登入狀態與 API token 的來源（目前沒有登入畫面，開發與測試用假 token）。
  final AuthSession auth;

  /// 向 Apple／Google 取得 ID token（#95）。預設是 stub；`AppServices.shell` 用原生登入。
  final SignInProvider signInProvider;

  /// 登入帳號的顯示資料（名稱、Email），供「我的」頁帳號卡顯示。
  final AccountProfile accountProfile;

  /// 拍攝結束時記錄這次拍攝；上傳失敗不影響拍攝，之後補送。
  final CaptureSessionRecorder captureSessions;

  /// 刪除帳號（伺服器與本機資料）。
  late final AccountService account;

  /// 會員閘門（#96）：判斷功能是否開放，狀態來自伺服器並快取在本機。
  late final MembershipGate membership;

  /// 商店（App Store／Google Play）。沒設定商品 id 時是 [UnavailableStoreClient]。
  final StoreClient store;

  /// 購買流程：商店交易 → 伺服器驗證 → 更新 [membership]。
  late final MembershipPurchases purchases;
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
