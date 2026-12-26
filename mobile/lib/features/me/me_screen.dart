import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../core/capture/photo_store.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_source_banner.dart';

/// App 版本，與 pubspec.yaml 的 version 同步更新。
const appVersionLabel = '0.1.0';

/// 我的頁元件的 key，測試用。
abstract final class MeKeys {
  static const clearPhotos = Key('me.clearPhotos');
  static const clearConfirm = Key('me.clearConfirm');
  static const clearCancel = Key('me.clearCancel');
}

/// 我的頁元件的 key，測試用（即時教練、AI 與授權說明）。
abstract final class MeScreenKeys {
  static const liveCoach = Key('me.liveCoach');
  static const aiNotice = Key('me.aiNotice');
  static const licenses = Key('me.licenses');
}

/// 我的：語言、姿勢資料來源、隱私、本機照片、即時教練、AI 與授權說明、版本。
class MeScreen extends StatefulWidget {
  const MeScreen({super.key});

  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  late PhotoStore _store;
  int? _photoCount;
  bool _wasActive = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _store = AppServicesScope.of(context).photoStore;
    // 分頁切回來（TickerMode 重新啟用）時重新數照片，拍完回到這頁才會是最新張數。
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_wasActive) _refreshCount();
    _wasActive = active;
  }

  Future<void> _refreshCount() async {
    int count;
    try {
      count = await _store.count();
    } catch (_) {
      count = 0;
    }
    if (mounted) setState(() => _photoCount = count);
  }

  Future<void> _clearPhotos() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final count = _photoCount ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.meClearPhotosTitle),
        content: Text(l10n.meClearPhotosBody(count)),
        actions: [
          TextButton(
            key: MeKeys.clearCancel,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: MeKeys.clearConfirm,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.meClearPhotosConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    int removed;
    try {
      removed = await _store.clearAll();
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.captureFailed)));
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.meClearPhotosDone(removed))));
    await _refreshCount();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = PoseSourceScope.of(context);
    final useApi = source.mode == PoseSourceMode.api;
    final count = _photoCount;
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
            key: MeKeys.clearPhotos,
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(l10n.meClearPhotos),
            subtitle: count == null
                ? null
                : Text(
                    count == 0
                        ? l10n.meClearPhotosEmpty
                        : l10n.meClearPhotosValue(count),
                  ),
            // 沒有照片時不需要清除；載入中也先停用，避免對話框顯示錯誤張數。
            enabled: count != null && count > 0,
            onTap: _clearPhotos,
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
