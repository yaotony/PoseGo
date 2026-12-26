import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/membership/membership_gate.dart';
import '../../core/membership/membership_status.dart';
import '../../core/membership/store_client.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_catalog.dart';
import '../../shared/poses/pose_photo.dart';
import '../../shared/widgets/sticker_card.dart';

/// 訂閱頁元件的 key，測試用。
abstract final class MembershipKeys {
  static const carousel = Key('membership.carousel');
  static Key planCard(MembershipPlan plan) =>
      Key('membership.plan.${plan.name}');
  static Key planPrice(MembershipPlan plan) =>
      Key('membership.planPrice.${plan.name}');
  static const planTrial = Key('membership.planTrial');
  static const planSkeleton = Key('membership.planSkeleton');
  static const plansError = Key('membership.plansError');
  static const plansRetry = Key('membership.plansRetry');
  static Key benefit(MembershipFeature feature) =>
      Key('membership.benefit.${feature.name}');
  static const agree = Key('membership.agree');
  static const primary = Key('membership.primary');
  static const restore = Key('membership.restore');
  static const terms = Key('membership.terms');
  static const autoRenew = Key('membership.autoRenew');
  static const privacy = Key('membership.privacy');
  static const faq = Key('membership.faq');
  static const faqDialog = Key('membership.faqDialog');
  static const memberBanner = Key('membership.memberBanner');
  static const manage = primary;
}

/// 頂部示範照輪播：海邊、山、城市各取第一個女生姿勢。
class MembershipCarousel extends StatelessWidget {
  const MembershipCarousel({super.key});

  static List<Pose> get _poses => [
    for (final scene in const [
      PoseScene.beach,
      PoseScene.mountain,
      PoseScene.city,
    ])
      PoseCatalog.all.firstWhere(
        (p) => p.scene == scene && p.gender == PoseGender.female,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.membershipCarouselSemantics,
      child: SizedBox(
        key: MembershipKeys.carousel,
        height: 220,
        child: PageView(
          controller: PageController(viewportFraction: 0.5),
          padEnds: true,
          children: [
            for (final pose in _poses)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.sm),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PoseGoRadius.sticker),
                  child: PosePhoto(pose: pose),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 一張方案卡。價格字串一律用商店回傳的在地化價格。
///
/// 年訂閱有試用時：試用字樣與「其後 {price}／年」同字級（Apple 3.1.2 要求價格不得比試用字樣小）。
class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.product,
    required this.selected,
    required this.onTap,
  });

  final StoreProduct product;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    final yearly = product.plan == MembershipPlan.yearly;
    final trial = yearly && product.introOfferEligible != false;
    // 試用字樣與價格用同一個樣式，確保價格不會比試用字樣小。
    final emphasis = theme.textTheme.titleMedium!;
    final name = yearly
        ? l10n.membershipPlanYearly
        : l10n.membershipPlanMonthly;
    final priceText = !yearly
        ? l10n.membershipPerMonth(product.price)
        : trial
        ? l10n.membershipThenPerYear(product.price)
        : l10n.membershipPerYear(product.price);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: SizedBox(
        width: 190,
        child: StickerCard.tone(
          key: MembershipKeys.planCard(product.plan),
          tone: selected ? StickerTone.yellow : StickerTone.white,
          palette: p,
          edgeWidth: selected ? PoseGoSticker.edgeLarge : PoseGoSticker.edge,
          padding: const EdgeInsets.all(PoseGoSpace.md),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(name, style: theme.textTheme.titleLarge),
                  ),
                  if (selected) const Icon(Icons.check_circle_rounded),
                ],
              ),
              const SizedBox(height: PoseGoSpace.sm),
              if (trial)
                Text(
                  l10n.membershipTrialBadge,
                  key: MembershipKeys.planTrial,
                  style: emphasis,
                ),
              Text(
                priceText,
                key: MembershipKeys.planPrice(product.plan),
                style: emphasis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 方案載入中的骨架。
class PlanSkeleton extends StatelessWidget {
  const PlanSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Semantics(
      label: l10n.membershipPlansLoading,
      child: Row(
        key: MembershipKeys.planSkeleton,
        children: [
          for (var i = 0; i < 2; i++) ...[
            if (i > 0) const SizedBox(width: PoseGoSpace.md),
            Container(
              width: 190,
              height: 130,
              decoration: BoxDecoration(
                color: p.mutedSurface,
                borderRadius: BorderRadius.circular(PoseGoRadius.sticker),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 一項會員權益：圖示、名稱、小字說明。
class BenefitTile extends StatelessWidget {
  const BenefitTile({super.key, required this.feature});

  final MembershipFeature feature;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (icon, title, body) = switch (feature) {
      MembershipFeature.allPoses => (
        Icons.accessibility_new_rounded,
        l10n.membershipBenefitPosesTitle,
        l10n.membershipBenefitPosesBody,
      ),
      MembershipFeature.allCompositionModes => (
        Icons.grid_on_rounded,
        l10n.membershipBenefitCompositionTitle,
        l10n.membershipBenefitCompositionBody,
      ),
      MembershipFeature.autoCountdownAndBurst => (
        Icons.timer_rounded,
        l10n.membershipBenefitAutoTitle,
        l10n.membershipBenefitAutoBody,
      ),
      MembershipFeature.hiResOriginal => (
        Icons.high_quality_rounded,
        l10n.membershipBenefitHiResTitle,
        l10n.membershipBenefitHiResBody,
      ),
      MembershipFeature.cloudSync => (
        Icons.cloud_sync_rounded,
        l10n.membershipBenefitCloudTitle,
        l10n.membershipBenefitCloudBody,
      ),
      MembershipFeature.adFree => (
        Icons.block_rounded,
        l10n.membershipBenefitAdFreeTitle,
        l10n.membershipBenefitAdFreeBody,
      ),
      MembershipFeature.earlyAccess => (
        Icons.new_releases_rounded,
        l10n.membershipBenefitEarlyTitle,
        l10n.membershipBenefitEarlyBody,
      ),
      MembershipFeature.advancedCoach => (
        Icons.record_voice_over_rounded,
        l10n.membershipBenefitCoachTitle,
        l10n.membershipBenefitCoachBody,
      ),
    };
    return Row(
      key: MembershipKeys.benefit(feature),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 24),
        const SizedBox(width: PoseGoSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              Text(body, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
