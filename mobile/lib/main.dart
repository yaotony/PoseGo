import 'package:flutter/widgets.dart';

import 'app/posego_app.dart';
import 'core/di/app_services.dart';
import 'core/licenses/third_party_licenses.dart';

void main() {
  ThirdPartyNotices.register();
  runApp(PoseGoApp(services: AppServices.shell()));
}
