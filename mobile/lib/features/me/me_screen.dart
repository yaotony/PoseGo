import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/about/about_info.dart';
import '../../core/capture/photo_store.dart';
import '../../core/consent/consent_store.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_source_banner.dart';

/// App 版本，讀不到 package_info 時的備用值，與 pubspec.yaml 的 version 同步更新。
const appVersionLabel = '0.1.0';

/// 我的頁元件的 key，測試用。
abstract final class MeKeys {
  static const guide = Key('me.guide');
  static const clearPhotos = Key('me.clearPhotos');
  static const clearConfirm = Key('me.clearConfirm');
  static const clearCancel = Key('me.clearCancel');
}

/// 我的頁其他元件的 key，測試用（同意、無障礙、關於）。
abstract final class MeScreenKeys {
  static const liveCoach = Key('me.liveCoach');
  static const cloudAnalysis = Key('me.cloudAnalysis');
  static const photoLocation = Key('me.photoLocation');
  static const voice = Key('me.a11y.voice');
  static const haptics = Key('me.a11y.haptics');
  static const largeText = Key('me.a11y.largeText');
  static const aiNotice = Key('me.aiNotice');
  static const licenses = Key('me.licenses');
  static const aiNoticeLicenses = Key('me.aiNotice.licenses');
  static const privacyPolicy = Key('me.privacyPolicy');
  static const version = Key('me.version');
  static const deleteAccount = Key('me.deleteAccount');
  static const deleteAccountContinue = Key('me.deleteAccount.continue');
  static const deleteAccountConfirm = Key('me.deleteAccount.confirm');
  static const deleteAccountCancel = Key('me.deleteAccount.cancel');
}

/// 我的：姿勢資料來源、隱私與同意（含清除本機照片）、無障礙設定、帳號、關於。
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
    final services = AppServicesScope.of(context);
    final source = PoseSourceScope.of(context);
    final useApi = source.mode == PoseSourceMode.api;
    final count = _photoCount;
    return Scaffold(
      key: ScreenKeys.me,
      appBar: AppBar(title: Text(l10n.meTitle)),
      body: ListView(
        // 內容延伸到浮動分頁列後面，底部要讓出分頁列的高度。
        padding: EdgeInsets.only(
          bottom: PoseGoSpace.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          // 構圖指南入口（#75）：首頁也有，這裡給從「我的」找功能的人。
          ListTile(
            key: MeKeys.guide,
            leading: const Icon(Icons.grid_3x3_rounded),
            title: Text(l10n.meCompositionGuide),
            subtitle: Text(l10n.homeGuideSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.compositionGuide),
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
          _SectionHeader(l10n.meSectionConsent),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(l10n.mePrivacy),
            subtitle: Text(l10n.mePrivacyValue),
          ),
          // 同意狀態變動（撤回、重新同意）立即反映在狀態列與拍攝畫面。
          ListenableBuilder(
            listenable: services.consent,
            builder: (context, _) => Column(
              children: [
                _ConsentTile(
                  switchKey: MeScreenKeys.liveCoach,
                  icon: Icons.accessibility_new,
                  title: l10n.meLiveCoach,
                  description: l10n.meLiveCoachValue,
                  purpose: ConsentPurpose.onDeviceLiveCoach,
                  store: services.consent,
                ),
                _ConsentTile(
                  switchKey: MeScreenKeys.cloudAnalysis,
                  icon: Icons.cloud_outlined,
                  title: l10n.meCloudAnalysis,
                  description: l10n.meCloudAnalysisValue,
                  purpose: ConsentPurpose.cloudPhotoAnalysis,
                  store: services.consent,
                ),
                _ConsentTile(
                  switchKey: MeScreenKeys.photoLocation,
                  icon: Icons.location_on_outlined,
                  title: l10n.mePhotoLocation,
                  description: l10n.mePhotoLocationValue,
                  purpose: ConsentPurpose.photoLocation,
                  store: services.consent,
                ),
              ],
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
          _SectionHeader(l10n.meSectionAccessibility),
          ListenableBuilder(
            listenable: services.accessibility,
            builder: (context, _) {
              final a11y = services.accessibility;
              return Column(
                children: [
                  SwitchListTile(
                    key: MeScreenKeys.voice,
                    secondary: const Icon(Icons.record_voice_over_outlined),
                    title: Text(l10n.meA11yVoice),
                    subtitle: Text(l10n.meA11yVoiceValue),
                    value: a11y.voiceGuidance,
                    onChanged: a11y.setVoiceGuidance,
                  ),
                  SwitchListTile(
                    key: MeScreenKeys.haptics,
                    secondary: const Icon(Icons.vibration),
                    title: Text(l10n.meA11yHaptics),
                    subtitle: Text(l10n.meA11yHapticsValue),
                    value: a11y.haptics,
                    onChanged: a11y.setHaptics,
                  ),
                  SwitchListTile(
                    key: MeScreenKeys.largeText,
                    secondary: const Icon(Icons.text_increase),
                    title: Text(l10n.meA11yLargeText),
                    subtitle: Text(l10n.meA11yLargeTextValue),
                    value: a11y.largeText,
                    onChanged: a11y.setLargeText,
                  ),
                ],
              );
            },
          ),
          _SectionHeader(l10n.meSectionAccount),
          ListenableBuilder(
            listenable: services.auth,
            builder: (context, _) => ListTile(
              key: MeScreenKeys.deleteAccount,
              leading: Icon(
                Icons.person_remove_outlined,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                l10n.meDeleteAccount,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              subtitle: Text(
                services.account.deletesServerAccount
                    ? l10n.meDeleteAccountValue
                    : l10n.meDeleteAccountLocalValue,
              ),
              onTap: () => _deleteAccount(context, services),
            ),
          ),
          _SectionHeader(l10n.meSectionAbout),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l10n.meLanguage),
            subtitle: Text(l10n.meLanguageValue),
          ),
          ListTile(
            key: MeScreenKeys.licenses,
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.meLicenses),
            subtitle: Text(l10n.meLicensesValue),
            onTap: () => _showLicenses(context),
          ),
          ListTile(
            key: MeScreenKeys.privacyPolicy,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.mePrivacyPolicy),
            subtitle: Text(l10n.mePrivacyPolicyValue),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => _openPrivacyPolicy(context, services),
          ),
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
        ],
      ),
    );
  }

  static Future<void> _openPrivacyPolicy(
    BuildContext context,
    AppServices services,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final opened = await services.openUrl(Uri.parse(privacyPolicyUrl));
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.mePrivacyPolicyOpenFailed)),
      );
    }
  }

  /// 刪除帳號：兩步確認（說明 → 無法復原），成功後清本機資料並登出。
  static Future<void> _deleteAccount(
    BuildContext context,
    AppServices services,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final account = services.account;
    final remote = account.deletesServerAccount;

    final proceed = await _confirm(
      context,
      title: l10n.meDeleteAccountTitle,
      body: remote ? l10n.meDeleteAccountBody : l10n.meDeleteAccountLocalBody,
      actionKey: MeScreenKeys.deleteAccountContinue,
      action: l10n.meDeleteAccountContinue,
    );
    if (!proceed || !context.mounted) return;
    final confirmed = await _confirm(
      context,
      title: l10n.meDeleteAccountConfirmTitle,
      body: l10n.meDeleteAccountConfirmBody,
      actionKey: MeScreenKeys.deleteAccountConfirm,
      action: l10n.meDeleteAccountConfirm,
      destructive: true,
    );
    if (!confirmed) return;

    try {
      await account.deleteAccount();
    } on Object {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.meDeleteAccountFailed)),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          remote ? l10n.meDeleteAccountDone : l10n.meDeleteAccountLocalDone,
        ),
      ),
    );
  }

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required Key actionKey,
    required String action,
    bool destructive = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            key: MeScreenKeys.deleteAccountCancel,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.meCancel),
          ),
          TextButton(
            key: actionKey,
            style: destructive
                ? TextButton.styleFrom(
                    foregroundColor: Theme.of(dialogContext).colorScheme.error,
                  )
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  static void _showLicenses(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showLicensePage(
      context: context,
      applicationName: l10n.appTitle,
      applicationVersion: appVersionLabel,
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
            key: MeScreenKeys.aiNoticeLicenses,
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _showLicenses(context);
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

/// 區段標題。
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PoseGoSpace.gutter,
          PoseGoSpace.xl,
          PoseGoSpace.gutter,
          PoseGoSpace.xs,
        ),
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: context.palette.inkMuted),
        ),
      ),
    );
  }
}

/// 同意項目：開關加上「何時同意或撤回」的狀態列。
class _ConsentTile extends StatelessWidget {
  const _ConsentTile({
    required this.switchKey,
    required this.icon,
    required this.title,
    required this.description,
    required this.purpose,
    required this.store,
  });

  final Key switchKey;
  final IconData icon;
  final String title;
  final String description;
  final ConsentPurpose purpose;
  final ConsentStore store;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final record = store.recordOf(purpose);
    final status = record == null
        ? l10n.meConsentNotSet
        : record.granted
        ? l10n.meConsentGrantedOn(record.recordedAt, record.policyVersion)
        : l10n.meConsentWithdrawnOn(record.recordedAt, record.policyVersion);
    return SwitchListTile(
      key: switchKey,
      secondary: Icon(icon),
      title: Text(title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(description),
          const SizedBox(height: PoseGoSpace.xs),
          Text(
            status,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: context.palette.inkMuted),
          ),
        ],
      ),
      value: store.isGranted(purpose),
      // 記下畫面上顯示的說明（語系與文字雜湊），同步到伺服器時作為舉證。
      onChanged: (value) => store.setGranted(
        purpose,
        value,
        notice: ConsentNotice.fromText(
          locale: Localizations.localeOf(context).toLanguageTag(),
          text: '$title\n$description',
        ),
      ),
    );
  }
}
