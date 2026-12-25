import 'package:flutter/widgets.dart';

import 'app/posego_app.dart';
import 'core/di/app_services.dart';

void main() {
  runApp(PoseGoApp(services: AppServices.shell()));
}
