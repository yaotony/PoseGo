import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../core/about/about_info.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import 'me_dialogs.dart';
import 'me_screen.dart';

/// 關於（#93）：版本、AI 與授權說明、開放原始碼授權、隱私政策。
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final services = AppServicesScope.of(context);
    return Scaffold(
      key: ScreenKeys.about,
      appBar: AppBar(title: Text(l10n.aboutTitle)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.meVersion),
            subtitle: FutureBuilder<String?>(
              future: loadAppVersionLabel(),
              builder: (context, snapshot) => Text(
                snapshot.data ?? appVersionLabel,
                key: MeScreenKeys.version,
              ),
            ),
          ),
          ListTile(
            key: MeScreenKeys.aiNotice,
            leading: const Icon(Icons.gavel_outlined),
            title: Text(l10n.meAiNotice),
            subtitle: Text(l10n.meAiNoticeValue),
            onTap: () => MeDialogs.showAiNotice(context),
          ),
          ListTile(
            key: MeScreenKeys.licenses,
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.meLicenses),
            subtitle: Text(l10n.meLicensesValue),
            onTap: () => MeDialogs.showLicenses(context),
          ),
          ListTile(
            key: MeScreenKeys.privacyPolicy,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.mePrivacyPolicy),
            subtitle: Text(l10n.mePrivacyPolicyValue),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => MeDialogs.openPrivacyPolicy(context, services),
          ),
        ],
      ),
    );
  }
}
