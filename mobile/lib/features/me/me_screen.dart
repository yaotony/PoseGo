import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../l10n/app_localizations.dart';

/// App 版本，與 pubspec.yaml 的 version 同步更新。
const appVersionLabel = '0.1.0';

/// 我的：語言、隱私、版本等設定的骨架。
class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: ScreenKeys.me,
      appBar: AppBar(title: Text(l10n.meTitle)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l10n.meLanguage),
            subtitle: Text(l10n.meLanguageValue),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(l10n.mePrivacy),
            subtitle: Text(l10n.mePrivacyValue),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.meVersion),
            subtitle: const Text(appVersionLabel),
          ),
        ],
      ),
    );
  }
}
