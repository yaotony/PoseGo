import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/demo/demo_poses.dart';
import '../../shared/widgets/posego_logo.dart';
import 'home_filters.dart';
import 'pose_sticker_pile.dart';

/// 首頁元件的 key，測試用。
abstract final class HomeKeys {
  static const search = Key('home.search');
  static const filters = Key('home.filters');
  static Key filter(HomeFilter filter) => Key('home.filter.${filter.name}');
  static Key pose(String id) => Key('home.pose.$id');
}

/// 姿勢圖鑑首頁（「行李箱貼紙」方向）。
///
/// 由上而下：貼紙式 logo 與搜尋鈕、大標「今天去哪裡？撕一張姿勢貼紙」、篩選 chip、
/// 四張交錯旋轉的姿勢貼紙。點貼紙進姿勢詳情。姿勢資料目前是合成假資料
/// （[DemoPoses]），篩選只切換選取狀態，還不會過濾內容。
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Set<HomeFilter> _selected = {...HomeFilter.initialSelection};

  void _toggle(HomeFilter filter, bool selected) {
    setState(() {
      if (selected) {
        _selected.add(filter);
      } else {
        _selected.remove(filter);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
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
            const SizedBox(height: PoseGoSpace.md),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PoseGoSpace.gutter,
              ),
              child: Semantics(
                container: true,
                label: l10n.homeFiltersLabel,
                child: Wrap(
                  key: HomeKeys.filters,
                  spacing: PoseGoSpace.sm,
                  runSpacing: PoseGoSpace.sm,
                  children: [
                    for (final filter in HomeFilter.values)
                      HomeFilterChip(
                        key: HomeKeys.filter(filter),
                        filter: filter,
                        selected: _selected.contains(filter),
                        onSelected: (v) => _toggle(filter, v),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: PoseGoSpace.lg),
            PoseStickerPile(
              poses: DemoPoses.all,
              keyFor: (pose) => HomeKeys.pose(pose.id),
              onTap: (pose) => context.push(Routes.poseDetail(pose.id)),
            ),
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
        ),
      ),
    );
  }
}
