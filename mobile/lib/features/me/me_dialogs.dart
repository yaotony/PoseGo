import 'package:flutter/material.dart';

import '../../core/about/about_info.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import 'me_screen.dart';

/// 我的頁、設定頁、關於頁共用的對話框與外部連結（#93）。
abstract final class MeDialogs {
  static Future<void> openPrivacyPolicy(
    BuildContext context,
    AppServices services,
  ) => _open(context, services, privacyPolicyUrl);

  static Future<void> openTerms(BuildContext context, AppServices services) =>
      _open(context, services, termsUrl);

  static Future<void> _open(
    BuildContext context,
    AppServices services,
    String url,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final opened = await services.openUrl(Uri.parse(url));
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.mePrivacyPolicyOpenFailed)),
      );
    }
  }

  static Future<void> openFeedback(
    BuildContext context,
    AppServices services,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final opened = await services.openUrl(
      Uri(
        scheme: 'mailto',
        path: 'feedback@posego.app',
        queryParameters: {'subject': '${l10n.appTitle} ${l10n.meGridFeedback}'},
      ),
    );
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.meFeedbackOpenFailed)),
      );
    }
  }

  static void showLicenses(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showLicensePage(
      context: context,
      applicationName: l10n.appTitle,
      applicationVersion: appVersionLabel,
    );
  }

  /// 即時教練的模型授權與 MediaPipe 使用量統計說明，可再開啟完整授權頁。
  static Future<void> showAiNotice(BuildContext context) {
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
              showLicenses(context);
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

  /// 清除本機照片：確認後清除，回傳是否有清除。
  static Future<bool> clearPhotos(
    BuildContext context,
    AppServices services, {
    required int count,
  }) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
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
    if (confirmed != true) return false;
    int removed;
    try {
      removed = await services.photoStore.clearAll();
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.captureFailed)));
      return false;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.meClearPhotosDone(removed))));
    return true;
  }

  /// 刪除帳號：兩步確認（說明 → 無法復原），成功後清本機資料並登出。
  static Future<void> deleteAccount(
    BuildContext context,
    AppServices services,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final account = services.account;
    final remote = account.deletesServerAccount;

    final proceed = await confirm(
      context,
      title: l10n.meDeleteAccountTitle,
      body: remote ? l10n.meDeleteAccountBody : l10n.meDeleteAccountLocalBody,
      actionKey: MeScreenKeys.deleteAccountContinue,
      action: l10n.meDeleteAccountContinue,
    );
    if (!proceed || !context.mounted) return;
    final confirmed = await confirm(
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

  static Future<bool> confirm(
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
}

/// 區段標題（設定頁、關於頁共用）。
class MeSectionHeader extends StatelessWidget {
  const MeSectionHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
