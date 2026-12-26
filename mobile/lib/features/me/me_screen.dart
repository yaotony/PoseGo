import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/consent/consent_store.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/sticker_card.dart';
import 'me_dialogs.dart';

/// App 版本，讀不到 package_info 時的備用值，與 pubspec.yaml 的 version 同步更新。
const appVersionLabel = '0.1.0';

/// 我的頁元件的 key，測試用。
abstract final class MeKeys {
  static const guide = Key('me.guide');
  static const accountCard = Key('me.accountCard');
  static const membershipBanner = Key('me.membershipBanner');
  static const gridSettings = Key('me.grid.settings');
  static const gridPhotos = Key('me.grid.photos');
  static const gridFeedback = Key('me.grid.feedback');
  static const gridAbout = Key('me.grid.about');
  static const terms = Key('me.terms');
  static const termsPrivacy = Key('me.terms.privacy');
  static const termsAi = Key('me.terms.ai');
  static const termsLicenses = Key('me.terms.licenses');
  static const clearPhotos = Key('me.clearPhotos');
  static const clearConfirm = Key('me.clearConfirm');
  static const clearCancel = Key('me.clearCancel');
}

/// 設定頁、帳號頁、關於頁沿用的 key（同意、無障礙、關於、刪除帳號）。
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

/// 我的（#93）：帳號卡、會員橫幅、功能格（構圖指南、設定、我的照片、意見回饋、關於）、條款列。
/// 開關類設定都在設定頁（#94）。
class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final services = AppServicesScope.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    return Scaffold(
      key: ScreenKeys.me,
      appBar: AppBar(title: Text(l10n.meTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          PoseGoSpace.gutter,
          PoseGoSpace.sm,
          PoseGoSpace.gutter,
          PoseGoSpace.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([
              services.auth,
              services.accountProfile,
            ]),
            builder: (context, _) => _AccountCard(
              signedIn: services.auth.isSignedIn,
              label: services.accountProfile.value?.label,
              onTap: () => context.push(
                services.auth.isSignedIn ? Routes.account : Routes.signIn,
              ),
            ),
          ),
          const SizedBox(height: PoseGoSpace.md),
          StickerCard.tone(
            key: MeKeys.membershipBanner,
            tone: StickerTone.grape,
            palette: p,
            angle: -1,
            padding: const EdgeInsets.fromLTRB(
              PoseGoSpace.lg,
              PoseGoSpace.md,
              PoseGoSpace.md,
              PoseGoSpace.md,
            ),
            onTap: () => context.push(Routes.membership),
            child: Row(
              children: [
                const Icon(Icons.workspace_premium_outlined, size: 28),
                const SizedBox(width: PoseGoSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.meMembershipBannerTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        l10n.meMembershipBannerBody,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: PoseGoSpace.sm),
                Text(
                  l10n.meMembershipBannerAction,
                  style: theme.textTheme.labelLarge,
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: PoseGoSpace.xl),
          StickerCard(
            padding: const EdgeInsets.symmetric(
              horizontal: PoseGoSpace.sm,
              vertical: PoseGoSpace.lg,
            ),
            child: Wrap(
              runSpacing: PoseGoSpace.lg,
              children: [
                _GridItem(
                  key: MeKeys.guide,
                  icon: Icons.grid_3x3_rounded,
                  label: l10n.meCompositionGuide,
                  onTap: () => context.push(Routes.compositionGuide),
                ),
                _GridItem(
                  key: MeKeys.gridSettings,
                  icon: Icons.tune_rounded,
                  label: l10n.meGridSettings,
                  onTap: () => context.push(Routes.settings),
                ),
                _GridItem(
                  key: MeKeys.gridPhotos,
                  icon: Icons.photo_library_outlined,
                  label: l10n.meGridPhotos,
                  onTap: () => context.push(Routes.myPhotos),
                ),
                _GridItem(
                  key: MeKeys.gridFeedback,
                  icon: Icons.chat_bubble_outline_rounded,
                  label: l10n.meGridFeedback,
                  onTap: () => MeDialogs.openFeedback(context, services),
                ),
                _GridItem(
                  key: MeKeys.gridAbout,
                  icon: Icons.info_outline,
                  label: l10n.meGridAbout,
                  onTap: () => context.push(Routes.about),
                ),
              ],
            ),
          ),
          const SizedBox(height: PoseGoSpace.xl),
          StickerCard(
            padding: const EdgeInsets.symmetric(
              horizontal: PoseGoSpace.sm,
              vertical: PoseGoSpace.lg,
            ),
            child: Wrap(
              runSpacing: PoseGoSpace.lg,
              children: [
                _GridItem(
                  key: MeKeys.terms,
                  icon: Icons.description_outlined,
                  label: l10n.meTerms,
                  onTap: () => MeDialogs.openTerms(context, services),
                ),
                _GridItem(
                  key: MeKeys.termsPrivacy,
                  icon: Icons.privacy_tip_outlined,
                  label: l10n.mePrivacyPolicy,
                  onTap: () => MeDialogs.openPrivacyPolicy(context, services),
                ),
                _GridItem(
                  key: MeKeys.termsAi,
                  icon: Icons.gavel_outlined,
                  label: l10n.meAiTerms,
                  onTap: () => MeDialogs.showAiNotice(context),
                ),
                _GridItem(
                  key: MeKeys.termsLicenses,
                  icon: Icons.menu_book_outlined,
                  label: l10n.meThirdPartyLicenses,
                  onTap: () => MeDialogs.showLicenses(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 頂部帳號卡：頭像、問候或名稱、右側箭頭。未登入進登入畫面，已登入進帳號頁。
class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.signedIn, required this.onTap, this.label});

  final bool signedIn;

  /// 登入後的名稱或 email（來自 AccountProfile）；沒有時顯示「已登入」。
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    return StickerCard(
      key: MeKeys.accountCard,
      padding: const EdgeInsets.all(PoseGoSpace.md),
      semanticLabel: l10n.meAccountCardSemantics,
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: p.mutedSurface,
            child: Icon(Icons.person_outline, size: 34, color: p.ink),
          ),
          const SizedBox(width: PoseGoSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  signedIn ? (label ?? l10n.meSignedIn) : l10n.meGreeting,
                  style: theme.textTheme.titleLarge,
                ),
                if (!signedIn)
                  Text(
                    l10n.meTapToSignIn,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: p.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

/// 功能格的一格：圖示加文字，一列四格。
class _GridItem extends StatelessWidget {
  const _GridItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: 0.25,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PoseGoRadius.chip),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: PoseGoSpace.xs),
          child: Column(
            children: [
              Icon(icon, size: 30),
              const SizedBox(height: PoseGoSpace.xs),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 同意項目：開關加上「何時同意或撤回」的狀態列（設定頁使用）。
class ConsentTile extends StatelessWidget {
  const ConsentTile({
    super.key,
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
