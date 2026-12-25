import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_catalog.dart';
import '../../shared/poses/pose_filter.dart';
import '../../shared/poses/pose_filter_bar.dart';
import '../../shared/poses/pose_sticker.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/favorite_button.dart';

/// 圖鑑元件的 key，測試用。
abstract final class GalleryKeys {
  static const filterKeys = PoseFilterKeys('gallery');
  static const list = Key('gallery.list');
  static const empty = Key('gallery.empty');
  static const clearFilters = Key('gallery.clearFilters');
  static Key section(PoseScene scene) => Key('gallery.section.${scene.name}');
  static Key pose(String id) => Key('gallery.pose.$id');
}

/// 姿勢圖鑑：頂部篩選列（人數、場景、難度），下方依場景分組的姿勢貼紙網格。
///
/// 篩選狀態與首頁共用（[PoseFilterScope]）；篩選結果為空時顯示空狀態與「清除篩選」。
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = PoseFilterScope.of(context);
    final groups = controller.value.groupByScene(PoseCatalog.all);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      key: ScreenKeys.gallery,
      appBar: AppBar(title: Text(l10n.galleryTitle)),
      body: ListView(
        key: GalleryKeys.list,
        padding: EdgeInsets.only(bottom: bottomInset + PoseGoSpace.xl),
        children: [
          const PoseFilterBar(keys: GalleryKeys.filterKeys),
          const SizedBox(height: PoseGoSpace.sm),
          if (groups.isEmpty)
            Column(
              key: GalleryKeys.empty,
              children: [
                EmptyState(
                  icon: Icons.collections_outlined,
                  title: l10n.galleryEmptyTitle,
                  body: l10n.galleryEmptyBody,
                ),
                OutlinedButton(
                  key: GalleryKeys.clearFilters,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(160, 56),
                  ),
                  onPressed: controller.clear,
                  child: Text(l10n.galleryClearFilters),
                ),
              ],
            )
          else
            for (final entry in groups.entries)
              _SceneSection(
                key: GalleryKeys.section(entry.key),
                scene: entry.key,
                poses: entry.value,
              ),
          const SizedBox(height: PoseGoSpace.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.gutter),
            child: Text(
              l10n.homeSyntheticNotice,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall!
                  .copyWith(color: context.palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一個場景的分組：標題（場景名＋式數）與兩欄貼紙網格。
class _SceneSection extends StatelessWidget {
  const _SceneSection({super.key, required this.scene, required this.poses});

  final PoseScene scene;
  final List<Pose> poses;

  /// 兩欄貼紙的旋轉角：同列左右相反、上下列也相反（±2–8°）。
  static const _angles = [-3.0, 3.0, 2.0, -2.0];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final rows = <Widget>[];
    for (var i = 0; i < poses.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: PoseGoSpace.lg));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var j = i; j < i + 2; j++) ...[
              if (j > i) const SizedBox(width: PoseGoSpace.lg),
              Expanded(
                child: j < poses.length
                    ? Stack(
                        children: [
                          PoseSticker(
                            key: GalleryKeys.pose(poses[j].slug),
                            pose: poses[j],
                            angle: _angles[j % _angles.length],
                            onTap: () =>
                                context.push(Routes.poseDetail(poses[j].slug)),
                          ),
                          Positioned(
                            top: PoseGoSpace.sm,
                            right: PoseGoSpace.sm,
                            child: FavoriteButton(slug: poses[j].slug),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PoseGoSpace.gutter,
        PoseGoSpace.lg,
        PoseGoSpace.gutter,
        PoseGoSpace.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(scene.label(l10n), style: theme.textTheme.headlineSmall),
                const SizedBox(width: PoseGoSpace.sm),
                Text(
                  l10n.galleryPoseCount(poses.length).toUpperCase(),
                  style: context.type.spec,
                ),
              ],
            ),
          ),
          const SizedBox(height: PoseGoSpace.md),
          ...rows,
        ],
      ),
    );
  }
}
