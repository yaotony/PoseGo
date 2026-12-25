import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../core/about/about_info.dart';
import '../../core/consent/consent_store.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';

/// 同意畫面按鈕的 key，測試用。
abstract final class ConsentKeys {
  static const agree = Key('consent.agree');
  static const decline = Key('consent.decline');
  static const privacyPolicy = Key('consent.privacyPolicy');
}

/// 首次使用前的「裝置端姿勢辨識」同意畫面。
///
/// 放在相機權限之後、拍攝畫面之前（由拍攝畫面在權限通過後導過來）。同意與
/// 拒絕都會寫入 [ConsentStore]；拒絕後拍攝畫面只用手動拍攝，且不載入 MediaPipe。
class CaptureConsentScreen extends StatelessWidget {
  const CaptureConsentScreen({super.key, this.poseId});

  /// 決定後進入拍攝畫面要對齊的姿勢。
  final String? poseId;

  void _decide(BuildContext context, bool granted) {
    AppServicesScope.of(context).consent.setGranted(
      ConsentPurpose.onDeviceLiveCoach,
      granted,
      source: ConsentSource.prompt,
    );
    context.pushReplacement(Routes.captureSessionFor(poseId));
  }

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final opened = await AppServicesScope.of(context)
        .openUrl(Uri.parse(privacyPolicyUrl));
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.mePrivacyPolicyOpenFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      key: ScreenKeys.captureConsent,
      appBar: AppBar(title: Text(l10n.consentTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  children: [
                    const Icon(Icons.accessibility_new, size: 80),
                    const SizedBox(height: 16),
                    Text(
                      l10n.consentHeadline,
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    _Point(
                      icon: Icons.phone_iphone,
                      text: l10n.consentPointOnDevice,
                    ),
                    _Point(
                      icon: Icons.insights_outlined,
                      text: l10n.consentPointMetrics,
                    ),
                    _Point(
                      icon: Icons.toggle_on_outlined,
                      text: l10n.consentPointOptOut,
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        key: ConsentKeys.privacyPolicy,
                        onPressed: () => _openPrivacyPolicy(context),
                        icon: const Icon(Icons.open_in_new, size: 20),
                        label: Text(l10n.consentPrivacyPolicy),
                      ),
                    ),
                  ],
                ),
              ),
              // 「同意」是一般動作，用主題的墨色按鈕，不用紅色（紅色只給主要動作）。
              FilledButton(
                key: ConsentKeys.agree,
                onPressed: () => _decide(context, true),
                child: Text(l10n.consentAgree),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                key: ConsentKeys.decline,
                onPressed: () => _decide(context, false),
                child: Text(l10n.consentDecline),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(text, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}
