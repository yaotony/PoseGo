import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';

/// App 版本，與 pubspec.yaml 的 version 同步更新。
const appVersionLabel = '0.1.0';

/// 我的頁元件的 key，測試用。
abstract final class MeScreenKeys {
  static const liveCoach = Key('me.liveCoach');
  static const aiNotice = Key('me.aiNotice');
  static const licenses = Key('me.licenses');
}

/// 我的：語言、隱私、即時教練、AI 與授權說明、版本。
class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final liveCoach = AppServicesScope.of(context).liveCoach.enabled;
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
          ValueListenableBuilder<bool>(
            valueListenable: liveCoach,
            builder: (context, enabled, _) => SwitchListTile(
              key: MeScreenKeys.liveCoach,
              secondary: const Icon(Icons.accessibility_new),
              title: Text(l10n.meLiveCoach),
              subtitle: Text(l10n.meLiveCoachValue),
              value: enabled,
              onChanged: (value) => liveCoach.value = value,
            ),
          ),
          ListTile(
            key: MeScreenKeys.aiNotice,
            leading: const Icon(Icons.gavel_outlined),
            title: Text(l10n.meAiNotice),
            subtitle: Text(l10n.meAiNoticeValue),
            onTap: () => _showAiNotice(context),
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

  /// 即時教練的模型授權與 MediaPipe 使用量統計說明，可再開啟完整授權頁。
  static Future<void> _showAiNotice(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.meAiNotice),
        content: SingleChildScrollView(child: Text(l10n.meAiNoticeBody)),
        actions: [
          TextButton(
            key: MeScreenKeys.licenses,
            onPressed: () {
              Navigator.of(dialogContext).pop();
              showLicensePage(
                context: context,
                applicationName: l10n.appTitle,
                applicationVersion: appVersionLabel,
              );
            },
            child: Text(l10n.meLicenses),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.meClose),
          ),
        ],
      ),
    );
  }
}
