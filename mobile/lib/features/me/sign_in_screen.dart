import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/about/about_info.dart';
import '../../core/auth/account_profile.dart';
import '../../core/auth/sign_in_provider.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/sticker_card.dart';

/// 登入畫面的 key，測試用。
abstract final class SignInKeys {
  static const apple = Key('signIn.apple');
  static const google = Key('signIn.google');
  static const agree = Key('signIn.agree');
  static const terms = Key('signIn.terms');
  static const privacy = Key('signIn.privacy');
}

/// 登入畫面（#95）：Apple（僅 iOS）與 Google 兩種方式，要先勾選同意條款才能按。
///
/// 成功後 `AuthSession.signIn(idToken)`、記下帳號名稱，回到上一頁並顯示「已登入」；
/// 使用者取消不提示；其他失敗顯示「登入失敗，請再試一次」。
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _termsTap = TapGestureRecognizer();
  final _privacyTap = TapGestureRecognizer();
  bool _agreed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _termsTap.onTap = () => _open(Uri.parse(termsUrl));
    _privacyTap.onTap = () => _open(Uri.parse(privacyPolicyUrl));
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  void _open(Uri url) => AppServicesScope.of(context).openUrl(url);

  Future<void> _signIn(SignInMethod method) async {
    if (_busy || !_agreed) return;
    final services = AppServicesScope.of(context);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _busy = true);
    try {
      final result = await services.signInProvider.signIn(method);
      if (result == null) {
        // 使用者取消：不提示。
        if (mounted) setState(() => _busy = false);
        return;
      }
      services.auth.signIn(result.idToken);
      services.accountProfile.value = AccountProfileData(
        displayName: result.displayName,
        email: result.email,
      );
      if (mounted && router.canPop()) router.pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.signInSucceeded)));
    } on Object {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.signInFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = context.palette;
    final enabled = _agreed && !_busy;
    // Apple 登入只在 iOS 提供（App Store 規定有第三方登入就要有 Apple；Android 先隱藏）。
    final showApple = defaultTargetPlatform == TargetPlatform.iOS;
    final linkStyle = theme.textTheme.bodyMedium?.copyWith(
      color: palette.ink,
      decoration: TextDecoration.underline,
      fontWeight: FontWeight.w700,
    );

    return Scaffold(
      key: ScreenKeys.signIn,
      appBar: AppBar(leading: const BackButton()),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: PoseGoSpace.xl),
              Text(l10n.signInTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: PoseGoSpace.sm),
              Text(
                l10n.signInSubtitle,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
              const SizedBox(height: PoseGoSpace.xxl),
              if (showApple) ...[
                _ProviderButton(
                  key: SignInKeys.apple,
                  icon: const Icon(Icons.apple, size: 24),
                  label: l10n.signInWithApple,
                  onTap: enabled ? () => _signIn(SignInMethod.apple) : null,
                ),
                const SizedBox(height: PoseGoSpace.lg),
              ],
              _ProviderButton(
                key: SignInKeys.google,
                // 不放 Google 商標圖檔，用字母 G 代替。
                icon: const Text(
                  'G',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                label: l10n.signInWithGoogle,
                onTap: enabled ? () => _signIn(SignInMethod.google) : null,
              ),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    key: SignInKeys.agree,
                    value: _agreed,
                    onChanged: (v) => setState(() => _agreed = v ?? false),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: PoseGoSpace.md),
                      child: Text.rich(
                        TextSpan(
                          style: theme.textTheme.bodyMedium,
                          children: [
                            TextSpan(text: l10n.signInAgreePrefix),
                            TextSpan(
                              text: l10n.signInTerms,
                              style: linkStyle,
                              recognizer: _termsTap,
                            ),
                            TextSpan(text: l10n.signInAgreeAnd),
                            TextSpan(
                              text: l10n.signInPrivacy,
                              style: linkStyle,
                              recognizer: _privacyTap,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: PoseGoSpace.lg),
            ],
          ),
        ),
      ),
    );
  }
}

/// 全寬的白底貼紙按鈕；[onTap] 為 null 時停用（半透明、不可點）。
class _ProviderButton extends StatelessWidget {
  const _ProviderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: StickerCard(
        onTap: onTap,
        semanticLabel: label,
        elevation: StickerElevation.low,
        padding: const EdgeInsets.symmetric(
          horizontal: PoseGoSpace.lg,
          vertical: PoseGoSpace.lg,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(width: 28, child: Center(child: icon)),
            const SizedBox(width: PoseGoSpace.md),
            Text(
              label,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
