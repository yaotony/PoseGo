import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose_filter.dart';
import '../../shared/poses/pose_filter_bar.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_source_banner.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/posego_logo.dart';
import 'pose_sticker_pile.dart';
import 'recent_poses_section.dart';

/// 首頁元件的 key，測試用。
abstract final class HomeKeys {
  static const search = Key('home.search');
  static const filterKeys = PoseFilterKeys('home');
  static const pileCaption = Key('home.pileCaption');
  static const empty = Key('home.empty');
  static const seeAll = Key('home.seeAll');
  static Key pose(String id) => Key('home.pose.$id');
}

/// 姿勢圖鑑首頁（「行李箱貼紙」方向）。
///
/// 由上而下：貼紙式 logo 與搜尋鈕、大標「今天去哪裡？撕一張姿勢貼紙」、人數與場景
/// 篩選列、四張交錯旋轉的姿勢貼紙、「看全部 N 式」。點貼紙進姿勢詳情；
/// 「看全部」清掉難度條件後進圖鑑，圖鑑沿用同一份場景與性別篩選，所以直接顯示
/// 該組全部姿勢。篩選狀態與圖鑑共用（[PoseFilterScope]）；貼紙堆的取法見
/// [PoseFilter.homePile]。
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    final controller = PoseFilterScope.of(context);
    final filter = controller.value;
    final source = PoseSourceScope.of(context);
    final pile = filter.homePile(source.poses);
    final total = filter.homeMatches(source.poses).length;
    final caption = _pileCaption(l10n, filter, total);
    // 分頁列是浮動的（Scaffold.extendBody），內容要讓出它的高度。
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      key: ScreenKeys.home,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(
            top: PoseGoSpace.md,
            bottom: bottomInset + PoseGoSpace.xl,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PoseGoSpace.gutter,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PoseGoLogo(),
                  const Spacer(),
                  IconButton(
                    key: HomeKeys.search,
                    tooltip: l10n.homeSearch,
                    onPressed: () => context.go(Routes.gallery),
                    icon: const Icon(Icons.search_rounded, size: 26),
                  ),
                ],
              ),
            ),
            const SizedBox(height: PoseGoSpace.xl),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PoseGoSpace.gutter,
              ),
              child: Semantics(
                header: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.homeTitle, style: theme.textTheme.headlineLarge),
                    Text(
                      l10n.homeTitleLine2,
                      style: theme.textTheme.headlineLarge,
                    ),
                  ],
                ),
              ),
            ),
            const RecentPosesSection(),
            const SizedBox(height: PoseGoSpace.sm),
            Semantics(
              container: true,
              label: l10n.homeFiltersLabel,
              child: const PoseFilterBar(
                keys: HomeKeys.filterKeys,
                showDifficulty: false,
              ),
            ),
            const PoseSourceBanner(),
            const SizedBox(height: PoseGoSpace.md),
            if (pile.isEmpty && source.isLoading)
              const SizedBox.shrink()
            else if (pile.isEmpty)
              EmptyState(
                key: HomeKeys.empty,
                icon: Icons.groups_outlined,
                title: l10n.homeEmptyTitle,
                body: l10n.homeEmptyBody,
              )
            else ...[
              if (caption != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    PoseGoSpace.gutter,
                    0,
                    PoseGoSpace.gutter,
                    PoseGoSpace.sm,
                  ),
                  child: Text(
                    caption,
                    key: HomeKeys.pileCaption,
                    style: theme.textTheme.labelMedium!.copyWith(color: p.ink),
                  ),
                ),
              PoseStickerPile(
                poses: pile,
                keyFor: (pose) => HomeKeys.pose(pose.slug),
                onTap: (pose) => context.push(Routes.poseDetail(pose.slug)),
              ),
              if (total > pile.length) ...[
                const SizedBox(height: PoseGoSpace.xl),
                Center(
                  child: OutlinedButton.icon(
                    key: HomeKeys.seeAll,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(160, 48),
                    ),
                    onPressed: () {
                      // 首頁沒有難度 chip，清掉圖鑑殘留的難度條件，才會看到全部。
                      controller.setDifficulty(null);
                      context.go(Routes.gallery);
                    },
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(l10n.homeSeeAll(total)),
                  ),
                ),
              ],
              const SizedBox(height: PoseGoSpace.lg),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PoseGoSpace.gutter,
                ),
                child: Text(
                  l10n.homeSyntheticNotice,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall!.copyWith(color: p.ink),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 貼紙堆上方的說明：選了場景與 1 人性別時，說明這疊是哪個場景、哪個性別、
  /// 共幾式（全部式數，不是貼紙堆的 4 張）。
  static String? _pileCaption(
    AppLocalizations l10n,
    PoseFilter filter,
    int count,
  ) {
    final scene = filter.scene;
    final gender = filter.people?.gender;
    if (scene == null || gender == null) return null;
    return l10n.homePileCaption(scene.label(l10n), gender.label(l10n), count);
  }
}
