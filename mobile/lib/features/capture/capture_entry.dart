import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../core/di/app_services.dart';

/// 從任何地方進入拍攝流程：走完過 onboarding 就直接進腳架拍攝畫面，否則先教學。
void openCapture(BuildContext context, {String? poseId}) {
  final completed = AppServicesScope.of(context).captureOnboarding.isCompleted;
  context.push(
    completed
        ? Routes.captureSessionFor(poseId)
        : Routes.captureOnboardingFor(poseId),
  );
}
