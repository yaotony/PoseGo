import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_catalog.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_copy.dart';
import '../../shared/poses/pose_photo.dart';
import '../../shared/widgets/sticker_card.dart';

/// 最近開啟區塊的 key，測試用。
abstract final class RecentKeys {
  static const section = Key('home.recent');
  static const list = Key('home.recent.list');
  static Key pose(String slug) => Key('home.recent.$slug');
}

/// 首頁「最近看過」：橫向小貼紙列，最近開啟的在最左。沒有紀錄時整段不顯示。
class RecentPosesSection extends StatelessWidget {
  const RecentPosesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = AppServicesScope.of(context).poseCollection;
    final source = PoseSourceScope.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final poses = [
          for (final slug in store.recents)
            ?(source.byId(slug) ?? PoseCatalog.byId(slug)),
        ];
        if (poses.isEmpty) return const SizedBox.shrink();
        return Column(
          key: RecentKeys.section,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PoseGoSpace.gutter,
                PoseGoSpace.md,
                PoseGoSpace.gutter,
                PoseGoSpace.sm,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.homeRecentTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            SizedBox(
              height: 108,
              child: ListView.separated(
                key: RecentKeys.list,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: PoseGoSpace.gutter,
                  vertical: PoseGoSpace.xs,
                ),
                itemCount: poses.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: PoseGoSpace.md),
                itemBuilder: (context, i) => _RecentTile(pose: poses[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.pose});

  final Pose pose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final name = PoseCopy.forPose(l10n, pose).name;
    return SizedBox(
      width: 84,
      child: StickerCard.tone(
        key: RecentKeys.pose(pose.slug),
        tone: pose.tone,
        palette: p,
        elevation: StickerElevation.low,
        padding: const EdgeInsets.all(PoseGoSpace.xs),
        semanticLabel: name,
        onTap: () => context.push(Routes.poseDetail(pose.slug)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PoseGoRadius.photo),
          child: PosePhoto(pose: pose),
        ),
      ),
    );
  }
}
