import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../core/camera/camera_permission.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';

/// onboarding 按鈕的 key，測試用。
abstract final class OnboardingKeys {
  static const next = Key('onboarding.next');
  static const back = Key('onboarding.back');
  static const finish = Key('onboarding.finish');
}

class _Step {
  const _Step(this.icon, this.title, this.body);

  final IconData icon;
  final String title;
  final String body;
}

/// 腳架拍攝 onboarding：架腳架、放手機、走進畫面三步。
///
/// 走完後記錄為已完成（之後中央相機鈕直接進拍攝畫面），再依相機權限分流：
/// 已允許就進腳架拍攝畫面，否則前往相機權限說明（只查詢狀態，不跳系統對話框）。
class CaptureOnboardingScreen extends StatefulWidget {
  const CaptureOnboardingScreen({super.key, this.poseId});

  /// 從姿勢詳情進來時要帶到拍攝畫面的姿勢。
  final String? poseId;

  @override
  State<CaptureOnboardingScreen> createState() =>
      _CaptureOnboardingScreenState();
}

class _CaptureOnboardingScreenState extends State<CaptureOnboardingScreen> {
  int _index = 0;

  Future<void> _finish() async {
    final services = AppServicesScope.of(context);
    services.captureOnboarding.markCompleted();
    final status = await services.cameraPermission.status();
    if (!mounted) return;
    if (status == CameraPermissionStatus.granted) {
      context.pushReplacement(Routes.captureSessionFor(widget.poseId));
    } else {
      context.push(
        Routes.capturePermissionFor(
          blocked:
              status == CameraPermissionStatus.permanentlyDenied ||
              status == CameraPermissionStatus.restricted,
          poseId: widget.poseId,
        ),
      );
    }
  }

  List<_Step> _steps(AppLocalizations l10n) => [
    _Step(
      Icons.camera_outdoor,
      l10n.onboardingTripodTitle,
      l10n.onboardingTripodBody,
    ),
    _Step(
      Icons.smartphone,
      l10n.onboardingPhoneTitle,
      l10n.onboardingPhoneBody,
    ),
    _Step(
      Icons.directions_walk,
      l10n.onboardingWalkInTitle,
      l10n.onboardingWalkInBody,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final steps = _steps(l10n);
    final step = steps[_index];
    final isLast = _index == steps.length - 1;

    return Scaffold(
      key: ScreenKeys.captureOnboarding,
      appBar: AppBar(title: Text(l10n.onboardingTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.onboardingStepCounter(_index + 1, steps.length),
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: (_index + 1) / steps.length),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(step.icon, size: 96),
                    const SizedBox(height: 24),
                    Text(
                      step.title,
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      step.body,
                      style: theme.textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              if (isLast)
                FilledButton(
                  key: OnboardingKeys.finish,
                  onPressed: _finish,
                  child: Text(l10n.onboardingFinish),
                )
              else
                FilledButton(
                  key: OnboardingKeys.next,
                  onPressed: () => setState(() => _index++),
                  child: Text(l10n.onboardingNext),
                ),
              const SizedBox(height: 12),
              OutlinedButton(
                key: OnboardingKeys.back,
                onPressed: _index == 0 ? null : () => setState(() => _index--),
                child: Text(l10n.onboardingBack),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
