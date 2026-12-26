import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/posego_app.dart';
import 'core/accessibility/accessibility_settings.dart';
import 'core/consent/consent_store.dart';
import 'core/collection/pose_collection_store.dart';
import 'core/di/app_services.dart';
import 'core/licenses/third_party_licenses.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ThirdPartyNotices.register();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    PoseGoApp(
      services: AppServices.shell(
        consent: SharedPrefsConsentStore(prefs),
        accessibility: AccessibilitySettings(
          store: SharedPrefsAccessibilityStore(prefs),
        ),
        poseCollection: SharedPrefsPoseCollectionStore(prefs),
      ),
    ),
  );
}
