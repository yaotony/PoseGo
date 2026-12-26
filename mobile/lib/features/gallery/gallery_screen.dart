import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_filter.dart';
import '../../shared/poses/pose_filter_bar.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_source_banner.dart';
import '../../shared/poses/pose_sticker.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/favorite_button.dart';
import '../../core/di/app_services.dart';
import '../../core/membership/membership_policy.dart';

/// 圖鑑元件的 key，測試用。
abstract final class GalleryKeys {
  static const filterKeys = PoseFilterKeys('gallery');
  static const list = Key('gallery.list');
  static const empty = Key('gallery.empty');
  static const clearFilters = Key('gallery.clearFilters');
  static Key section(PoseScene scene) => Key('gallery.section.${scene.name}');
  static Key toggle(PoseScene scene) => Key('gallery.toggle.${scene.name}');
  static Key pose(String id) => Key('gallery.pose.$id');
}

/// 姿勢圖鑑：頂部搜尋框與篩選列（人數、場景、難度、風格、相機角度），下方依場景分組的姿勢貼紙網格。
///
/// 篩選狀態與首頁共用（[PoseFilterScope]）；篩選結果為空時顯示空狀態與「清除篩選」。
/// 每個場景最多 40 式，全部攤開太長：有多個場景時每組先顯示 [_previewCount] 式
/// （女、男各半，見 [PoseFilter.preview]），按「看全部 N 式」就地展開；
/// 只剩一個場景（例如從首頁「看全部」進來）時直接全部顯示。
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  static const _previewCount = 4;

  /// 使用者展開的場景。
  final _expanded = <PoseScene>{};

  void _toggle(PoseScene scene) => setState(() {
    if (!_expanded.remove(scene)) _expanded.add(scene);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = PoseFilterScope.of(context);
    final source = PoseSourceScope.of(context);
    final groups = controller.value.groupByScene(source.poses);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      key: ScreenKeys.gallery,
      appBar: AppBar(title: Text(l10n.galleryTitle)),
      body: ListView(
        key: GalleryKeys.list,
        padding: EdgeInsets.only(bottom: bottomInset + PoseGoSpace.xl),
        children: [
          const PoseSourceBanner(),
          const PoseFilterBar(
            keys: GalleryKeys.filterKeys,
            showSearchAndExtras: true,
          ),
          const SizedBox(height: PoseGoSpace.sm),
          if (source.isLoading && groups.isEmpty)
            const SizedBox.shrink()
          else if (groups.isEmpty)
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
                previewCount: groups.length == 1 ? null : _previewCount,
                expanded: _expanded.contains(entry.key),
                onToggle: () => _toggle(entry.key),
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

/// 一個場景的分組：標題（場景名＋式數）、兩欄貼紙網格，以及展開／收合鈕。
class _SceneSection extends StatelessWidget {
  const _SceneSection({
    super.key,
    required this.scene,
    required this.poses,
    required this.previewCount,
    required this.expanded,
    required this.onToggle,
  });

  final PoseScene scene;
  final List<Pose> poses;

  /// 收合時顯示幾式；null 代表不收合（只有一個場景時）。
  final int? previewCount;
  final bool expanded;
  final VoidCallback onToggle;

  /// 兩欄貼紙的旋轉角：同列左右相反、上下列也相反（±2–8°）。
  static const _angles = [-3.0, 3.0, 2.0, -2.0];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // 會員狀態變了（購買完成、過期、登出）要重畫鎖頭。
    listenable: AppServicesScope.of(context).membership,
    builder: (context, _) => _buildContent(context),
  );

  Widget _buildContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final gate = AppServicesScope.of(context).membership;
    final limit = previewCount;
    final collapsible = limit != null && poses.length > limit;
    final shown = collapsible && !expanded
        ? PoseFilter.preview(poses, limit: limit)
        : poses;
    final rows = <Widget>[];
    for (var i = 0; i < shown.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: PoseGoSpace.lg));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var j = i; j < i + 2; j++) ...[
              if (j > i) const SizedBox(width: PoseGoSpace.lg),
              Expanded(
                child: j < shown.length
                    ? Stack(
                        children: [
                          // 會員閘門（#96）：鎖住的姿勢點了進訂閱頁，不進詳情。
                          PoseSticker(
                            key: GalleryKeys.pose(shown[j].slug),
                            pose: shown[j],
                            angle: _angles[j % _angles.length],
                            locked: !MembershipPolicy.isPoseUnlocked(
                              shown[j].slug,
                              gate,
                            ),
                            onTap: () => context.push(
                              MembershipPolicy.isPoseUnlocked(
                                    shown[j].slug,
                                    gate,
                                  )
                                  ? Routes.poseDetail(shown[j].slug)
                                  : Routes.membership,
                            ),
                          ),
                          Positioned(
                            top: PoseGoSpace.sm,
                            right: PoseGoSpace.sm,
                            child: FavoriteButton(slug: shown[j].slug),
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
          if (collapsible) ...[
            const SizedBox(height: PoseGoSpace.lg),
            Center(
              child: OutlinedButton.icon(
                key: GalleryKeys.toggle(scene),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(160, 48),
                ),
                onPressed: () {
                  onToggle();
                  // 收合後清單變短，捲回這個場景的標題，免得畫面停在別的場景中間。
                  if (expanded) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (context.mounted) {
                        Scrollable.ensureVisible(
                          context,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    });
                  }
                },
                icon: Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
                label: Text(
                  expanded
                      ? l10n.galleryCollapse
                      : l10n.gallerySeeAll(poses.length),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
