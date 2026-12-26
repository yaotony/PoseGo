import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/about/about_info.dart';
import '../../core/di/app_services.dart';
import '../../core/membership/membership_config.dart';
import '../../core/membership/membership_gate.dart';
import '../../core/membership/membership_purchases.dart';
import '../../core/membership/membership_status.dart';
import '../../core/membership/store_client.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/sticker_card.dart';
import 'membership_widgets.dart';

export 'membership_widgets.dart' show MembershipKeys;

/// 會員訂閱頁（#96）：示範照輪播、方案卡、八項權益、同意勾選與購買按鈕。
///
/// 價格一律用商店回傳的字串；購買結果由 [MembershipPurchases] 驗證後才開通，
/// 這個畫面只負責顯示與觸發。
class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key});

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

enum _PlansPhase { loading, ready, error }

class _MembershipScreenState extends State<MembershipScreen> {
  late AppServices _services;
  bool _bound = false;

  _PlansPhase _phase = _PlansPhase.loading;
  List<StoreProduct> _products = const [];
  MembershipPlan _selected = MembershipPlan.yearly;
  bool _agreed = false;
  bool _restoring = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bound) return;
    _bound = true;
    _services = AppServicesScope.of(context);
    _services.purchases.state.addListener(_onPurchaseState);
    unawaited(_loadProducts());
  }

  @override
  void dispose() {
    if (_bound) _services.purchases.state.removeListener(_onPurchaseState);
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() => _phase = _PlansPhase.loading);
    try {
      final found = await _services.store.products(MembershipConfig.productIds);
      if (!mounted) return;
      // 年訂閱排第一張。
      final sorted = [...found]
        ..sort((a, b) => a.plan.index.compareTo(b.plan.index));
      setState(() {
        _products = sorted;
        _phase = sorted.isEmpty ? _PlansPhase.error : _PlansPhase.ready;
        if (sorted.isNotEmpty && !sorted.any((p) => p.plan == _selected)) {
          _selected = sorted.first.plan;
        }
      });
    } on Object catch (e) {
      debugPrint('取得訂閱方案失敗：${e.runtimeType}');
      if (mounted) setState(() => _phase = _PlansPhase.error);
    }
  }

  void _onPurchaseState() {
    if (!mounted) return;
    final purchases = _services.purchases;
    final state = purchases.state.value;
    final l10n = AppLocalizations.of(context);
    final message = switch (state.phase) {
      PurchasePhase.success => l10n.membershipSuccess,
      PurchasePhase.pending => l10n.membershipPending,
      PurchasePhase.failed => switch (state.failure) {
        PurchaseFailure.ownedByOtherAccount => l10n.membershipFailedOwned,
        PurchaseFailure.rejected => l10n.membershipFailedRejected,
        PurchaseFailure.cannotConfirm => l10n.membershipFailedCannotConfirm,
        _ => l10n.membershipFailedStore,
      },
      _ => null,
    };
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
    // 提示顯示過就還原成閒置，下次進來不會再看到舊結果。
    if (state.phase == PurchasePhase.success ||
        state.phase == PurchasePhase.failed ||
        state.phase == PurchasePhase.cancelled) {
      purchases.reset();
    }
    setState(() {});
  }

  StoreProduct? get _selectedProduct {
    for (final p in _products) {
      if (p.plan == _selected) return p;
    }
    return null;
  }

  Future<void> _onPrimary() async {
    final gate = _services.membership;
    if (gate.isMember) {
      final url = _services.purchases.platform == 'apple'
          ? MembershipConfig.appleManageUrl
          : MembershipConfig.googleManageUrl;
      await _services.openUrl(Uri.parse(url));
      return;
    }
    final product = _selectedProduct;
    if (product == null) return;
    if (!_services.auth.isSignedIn) {
      // 會員綁帳號：先登入，登入後回到這一頁再購買。
      unawaited(context.push(Routes.signIn));
      return;
    }
    await _services.purchases.buy(product);
  }

  Future<void> _onRestore() async {
    if (_restoring) return;
    setState(() => _restoring = true);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (_services.auth.isSignedIn) {
        await _services.purchases.restore();
      } else {
        unawaited(context.push(Routes.signIn));
        return;
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
    if (!mounted) return;
    if (!_services.membership.isMember) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.membershipRestoreNone)),
      );
    }
  }

  Future<void> _openFaq() => showDialog<void>(
    context: context,
    builder: (context) => const _FaqDialog(),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final gate = _services.membership;
    return Scaffold(
      key: ScreenKeys.membership,
      appBar: AppBar(title: Text(l10n.membershipTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([gate, _services.purchases.state]),
        builder: (context, _) {
          final isMember = gate.isMember;
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    PoseGoSpace.gutter,
                    PoseGoSpace.sm,
                    PoseGoSpace.gutter,
                    PoseGoSpace.lg,
                  ),
                  children: [
                    if (isMember) ...[
                      _MemberBanner(status: gate.value),
                      const SizedBox(height: PoseGoSpace.md),
                    ],
                    const MembershipCarousel(),
                    const SizedBox(height: PoseGoSpace.md),
                    Text(
                      l10n.membershipHeroTagline,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: PoseGoSpace.lg),
                    _buildPlans(context),
                    const SizedBox(height: PoseGoSpace.xl),
                    _buildBenefits(),
                  ],
                ),
              ),
              _BottomBar(
                isMember: isMember,
                agreed: _agreed,
                onAgreedChanged: (v) => setState(() => _agreed = v),
                label: _primaryLabel(l10n, isMember),
                inProgress: _services.purchases.state.value.inProgress,
                canPurchase: isMember || _selectedProduct != null,
                onPrimary: _onPrimary,
                onRestore: _restoring ? null : _onRestore,
                onTerms: () =>
                    _services.openUrl(Uri.parse(MembershipConfig.termsUrl)),
                onPrivacy: () => _services.openUrl(Uri.parse(privacyPolicyUrl)),
                onFaq: _openFaq,
              ),
            ],
          );
        },
      ),
    );
  }

  String _primaryLabel(AppLocalizations l10n, bool isMember) {
    if (isMember) return l10n.membershipManage;
    if (_services.purchases.state.value.inProgress) {
      return l10n.membershipProcessing;
    }
    final product = _selectedProduct;
    if (_selected == MembershipPlan.monthly) {
      return l10n.membershipSubscribeMonthly;
    }
    return product?.introOfferEligible == false
        ? l10n.membershipSubscribeYearly
        : l10n.membershipStartTrial;
  }

  Widget _buildPlans(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (_phase) {
      case _PlansPhase.loading:
        return const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: PlanSkeleton(),
        );
      case _PlansPhase.error:
        return Column(
          key: MembershipKeys.plansError,
          children: [
            Text(
              l10n.membershipPlansError,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            TextButton(
              key: MembershipKeys.plansRetry,
              onPressed: _loadProducts,
              child: Text(l10n.membershipPlansRetry),
            ),
          ],
        );
      case _PlansPhase.ready:
        return SizedBox(
          height: 156,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final product in _products)
                Padding(
                  padding: const EdgeInsets.only(right: PoseGoSpace.md),
                  child: PlanCard(
                    product: product,
                    selected: product.plan == _selected,
                    onTap: () => setState(() => _selected = product.plan),
                  ),
                ),
            ],
          ),
        );
    }
  }

  Widget _buildBenefits() {
    final features = MembershipFeature.values;
    return Wrap(
      runSpacing: PoseGoSpace.lg,
      children: [
        for (final feature in features)
          FractionallySizedBox(
            widthFactor: 0.5,
            child: Padding(
              padding: const EdgeInsets.only(right: PoseGoSpace.sm),
              child: BenefitTile(feature: feature),
            ),
          ),
      ],
    );
  }
}

/// 已是會員：顯示到期日。
class _MemberBanner extends StatelessWidget {
  const _MemberBanner({required this.status});

  final MembershipStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expires = status.expiresAt;
    return StickerCard.tone(
      key: MembershipKeys.memberBanner,
      tone: StickerTone.mint,
      palette: context.palette,
      padding: const EdgeInsets.all(PoseGoSpace.md),
      child: Row(
        children: [
          const Icon(Icons.workspace_premium_rounded),
          const SizedBox(width: PoseGoSpace.sm),
          Expanded(
            child: Text(
              expires == null
                  ? l10n.membershipTitle
                  : l10n.membershipActiveBanner(expires.toLocal()),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// 底部固定區：同意勾選、主要按鈕、底部連結列。
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.isMember,
    required this.agreed,
    required this.onAgreedChanged,
    required this.label,
    required this.inProgress,
    required this.canPurchase,
    required this.onPrimary,
    required this.onRestore,
    required this.onTerms,
    required this.onPrivacy,
    required this.onFaq,
  });

  final bool isMember;
  final bool agreed;
  final ValueChanged<bool> onAgreedChanged;
  final String label;
  final bool inProgress;
  final bool canPurchase;
  final VoidCallback onPrimary;
  final VoidCallback? onRestore;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;
  final VoidCallback onFaq;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    final enabled = canPurchase && !inProgress && (isMember || agreed);
    final linkStyle = theme.textTheme.bodySmall!.copyWith(
      decoration: TextDecoration.underline,
    );
    return Material(
      color: p.ground,
      elevation: 4,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: PoseGoSpace.sm),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            PoseGoSpace.gutter,
            PoseGoSpace.sm,
            PoseGoSpace.gutter,
            0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isMember)
                Row(
                  children: [
                    Checkbox(
                      key: MembershipKeys.agree,
                      value: agreed,
                      onChanged: (v) => onAgreedChanged(v ?? false),
                    ),
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            l10n.membershipAgreePrefix,
                            style: theme.textTheme.bodySmall,
                          ),
                          _Link(
                            key: MembershipKeys.terms,
                            text: l10n.membershipTerms,
                            style: linkStyle,
                            onTap: onTerms,
                          ),
                          Text(
                            l10n.membershipAgreeAnd,
                            style: theme.textTheme.bodySmall,
                          ),
                          _Link(
                            key: MembershipKeys.autoRenew,
                            text: l10n.membershipAutoRenew,
                            style: linkStyle,
                            onTap: onTerms,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(PoseGoRadius.sticker),
                  boxShadow: PoseGoShadow.low(p.ink),
                ),
                child: FilledButton(
                  key: MembershipKeys.primary,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.primaryAction,
                    foregroundColor: p.onPrimaryAction,
                    textStyle: theme.textTheme.titleMedium,
                  ),
                  onPressed: enabled ? onPrimary : null,
                  child: inProgress
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: PoseGoSpace.sm),
                            Text(label),
                          ],
                        )
                      : Text(label),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  _FooterButton(
                    key: MembershipKeys.restore,
                    text: l10n.membershipRestore,
                    onTap: onRestore,
                  ),
                  _FooterButton(text: l10n.membershipTerms, onTap: onTerms),
                  _FooterButton(
                    key: MembershipKeys.privacy,
                    text: l10n.membershipPrivacy,
                    onTap: onPrivacy,
                  ),
                  _FooterButton(
                    key: MembershipKeys.faq,
                    text: l10n.membershipFaq,
                    onTap: onFaq,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({
    super.key,
    required this.text,
    required this.style,
    required this.onTap,
  });

  final String text;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Center(widthFactor: 1, child: Text(text, style: style)),
    ),
  );
}

class _FooterButton extends StatelessWidget {
  const _FooterButton({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      minimumSize: const Size(48, 40),
      padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.sm),
      visualDensity: VisualDensity.compact,
    ),
    child: Text(text, style: Theme.of(context).textTheme.labelMedium),
  );
}

/// 常見問題：怎麼取消、試用結束會怎樣、換手機怎麼恢復。
class _FaqDialog extends StatelessWidget {
  const _FaqDialog();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final items = [
      (l10n.membershipFaqCancelQ, l10n.membershipFaqCancelA),
      (l10n.membershipFaqTrialQ, l10n.membershipFaqTrialA),
      (l10n.membershipFaqRestoreQ, l10n.membershipFaqRestoreA),
    ];
    return AlertDialog(
      key: MembershipKeys.faqDialog,
      title: Text(l10n.membershipFaq),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (q, a) in items) ...[
              Text(q, style: theme.textTheme.titleSmall),
              const SizedBox(height: PoseGoSpace.xs),
              Text(a, style: theme.textTheme.bodyMedium),
              const SizedBox(height: PoseGoSpace.md),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.membershipFaqClose),
        ),
      ],
    );
  }
}
