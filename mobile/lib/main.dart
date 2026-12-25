import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/posego_app.dart';
import 'core/collection/pose_collection_store.dart';
import 'core/di/app_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    PoseGoApp(
      services: AppServices.shell(
        poseCollection: SharedPrefsPoseCollectionStore(prefs),
      ),
    ),
  );
}
