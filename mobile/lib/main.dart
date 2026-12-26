import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/posego_app.dart';
import 'core/about/about_info.dart';
import 'core/accessibility/accessibility_settings.dart';
import 'core/capture/capture_settings.dart';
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
  if (_apiBaseUrl.isNotEmpty) {
    final client = HttpPoseGoApiClient(
      baseUrl: Uri.parse(_apiBaseUrl),
      auth: auth,
    );
    apiClient = client;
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

        poseCollection: collection,
        auth: auth,
        captureSessions: recorder,
        apiClient: apiClient,
      ),
    ),
  );
}
