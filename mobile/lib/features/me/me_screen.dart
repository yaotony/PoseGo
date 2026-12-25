import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_source_banner.dart';

/// App 版本，與 pubspec.yaml 的 version 同步更新。
const appVersionLabel = '0.1.0';

/// 我的：語言、姿勢資料來源、隱私、版本等設定。
class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = PoseSourceScope.of(context);
    final useApi = source.mode == PoseSourceMode.api;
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
          // 姿勢資料來源：預設本機 catalog，開啟後改讀 API（連不上時退回本機並提示）。
          SwitchListTile(
            key: PoseSourceKeys.toggle,
            secondary: const Icon(Icons.cloud_outlined),
            title: Text(l10n.poseSourceTitle),
            subtitle: Text(
              useApi
                  ? l10n.poseSourceApiSubtitle
                  : l10n.poseSourceLocalSubtitle,
            ),
            value: useApi,
            onChanged: (value) => source.setMode(
              value ? PoseSourceMode.api : PoseSourceMode.local,
            ),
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
