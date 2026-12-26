import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/posego_app.dart';
import 'core/about/about_info.dart';
import 'core/accessibility/accessibility_settings.dart';
import 'core/accessibility/tts_voice_speaker.dart';
import 'core/capture/capture_settings.dart';
import 'core/capture/group_chant.dart';
import 'core/capture/composition_guide_settings.dart';
import 'core/api/http_posego_api_client.dart';
import 'core/api/posego_api_client.dart';
import 'core/auth/auth_session.dart';
import 'core/collection/pose_collection_store.dart';
import 'core/collection/synced_pose_collection_store.dart';
import 'core/consent/consent_store.dart';
import 'core/consent/synced_consent_store.dart';
import 'core/di/app_services.dart';
import 'core/licenses/third_party_licenses.dart';
import 'core/membership/in_app_purchase_store_client.dart';
import 'core/membership/membership_api.dart';
import 'core/membership/membership_config.dart';
import 'core/membership/membership_gate.dart';
import 'core/membership/membership_purchases.dart';
import 'core/membership/store_client.dart';
import 'core/sync/capture_session_recorder.dart';

/// API 位址，含版本前綴，例如 `http://10.0.2.2:8000/api/v1`。沒設定就不同步（只用本機）。
const _apiBaseUrl = String.fromEnvironment('POSEGO_API_BASE_URL');

/// 開發用 token（`backend/scripts/dev_auth.py` 簽發）。正式的登入畫面接上 OIDC 之前，
/// 只有開發時才用 `--dart-define` 帶入（release build 會忽略）；不要寫進原始碼。
const _devToken = String.fromEnvironment('POSEGO_DEV_TOKEN');

/// 同意紀錄的 `source`。
String _consentSource() => switch (defaultTargetPlatform) {
  TargetPlatform.iOS => 'ios',
  _ => 'android',
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ThirdPartyNotices.register();
  final prefs = await SharedPreferences.getInstance();
  final localCollection = SharedPrefsPoseCollectionStore(prefs);
  final localConsent = SharedPrefsConsentStore(prefs);

  // release build 一律忽略開發用 token。
  final devToken = kReleaseMode || _devToken.isEmpty ? null : _devToken;
  final auth = InMemoryAuthSession(token: devToken);
  PoseCollectionStore collection = localCollection;
  ConsentStore consent = localConsent;
  CaptureSessionRecorder recorder = const NoopCaptureSessionRecorder();
  PoseGoApiClient? apiClient;
  MembershipApi? membershipApi;
  if (_apiBaseUrl.isNotEmpty) {
    final client = HttpPoseGoApiClient(
      baseUrl: Uri.parse(_apiBaseUrl),
      auth: auth,
    );
    apiClient = client;
    membershipApi = client;
    final synced = SyncedPoseCollectionStore(
      local: localCollection,
      client: client,
      auth: auth,
      prefs: prefs,
    );
    collection = synced;
    final syncedConsent = SyncedConsentStore(
      local: localConsent,
      client: client,
      auth: auth,
      prefs: prefs,
      source: _consentSource(),
      appVersion: await loadAppVersionCode(),
    );
    consent = syncedConsent;
    recorder = QueuedCaptureSessionRecorder(
      client: client,
      auth: auth,
      prefs: prefs,
    );
    // 啟動時補同步、補送先前沒送成的同意與拍攝紀錄；失敗不影響使用。
    synced.start();
    syncedConsent.start();
    recorder.flushPending();
  }

  // 會員閘門（#96）：狀態快取在本機，登入後向伺服器更新。兩個商品 id 都設定了才接商店，
  // 否則訂閱頁顯示「暫時無法取得方案」。
  final membership = MembershipGate(
    cache: SharedPrefsMembershipCache(prefs),
    api: membershipApi,
    auth: auth,
  );
  final StoreClient store = MembershipConfig.configured
      ? InAppPurchaseStoreClient()
      : const UnavailableStoreClient();
  final purchases = MembershipPurchases(
    store: store,
    api: membershipApi,
    gate: membership,
    auth: auth,
  );
  membership.start();
  purchases.start();

  runApp(
    PoseGoApp(
      services: AppServices.shell(
        consent: consent,
        accessibility: AccessibilitySettings(
          store: SharedPrefsAccessibilityStore(prefs),
        ),
        compositionGuide: CompositionGuideSettings(
          store: SharedPrefsCompositionGuideStore(prefs),
        ),
        captureSettings: CaptureSettings(
          store: SharedPrefsCaptureSettingsStore(prefs),
        ),
        chantSettings: ChantSettings(
          store: SharedPrefsChantSettingsStore(prefs),
        ),

        poseCollection: collection,
        auth: auth,
        captureSessions: recorder,
        apiClient: apiClient,
        membership: membership,
        store: store,
        purchases: purchases,
        // 語系沿用 App 的預設解析（跟隨系統語言）：zh 念 zh-TW，其他念 en-US。
        voiceSpeaker: TtsVoiceSpeaker(
          locale: () => WidgetsBinding.instance.platformDispatcher.locale,
        ),
      ),
    ),
  );
}
