import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_catalog.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_sticker.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/favorite_button.dart';

/// 收藏頁元件的 key，測試用。
abstract final class FavoritesKeys {
  static const list = Key('favorites.list');
  static const empty = Key('favorites.empty');
  static const browse = Key('favorites.browse');
  static Key pose(String slug) => Key('favorites.pose.$slug');
}

/// 收藏：收藏的姿勢貼紙兩欄網格（最新收藏在前），沒有收藏時顯示空狀態並引導到圖鑑。
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = AppServicesScope.of(context).poseCollection;
    final source = PoseSourceScope.of(context);
    return Scaffold(
      key: ScreenKeys.favorites,
      appBar: AppBar(title: Text(l10n.favoritesTitle)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          // 目錄裡找不到的 slug（例如姿勢下架）直接略過。
          final poses = [
            for (final slug in store.favorites)
              ?(source.byId(slug) ?? PoseCatalog.byId(slug)),
          ];
          if (poses.isEmpty) {
            return EmptyState(
              key: FavoritesKeys.empty,
              icon: Icons.favorite_outline,
              title: l10n.favoritesEmptyTitle,
              body: l10n.favoritesEmptyBody,
              action: FilledButton(
                key: FavoritesKeys.browse,
                onPressed: () => context.go(Routes.gallery),
                child: Text(l10n.favoritesEmptyAction),
              ),
            );
          }
          return _FavoritesGrid(poses: poses);
        },
      ),
    );
  }
}

class _FavoritesGrid extends StatelessWidget {
  const _FavoritesGrid({required this.poses});

  final List<Pose> poses;

  /// 兩欄貼紙的旋轉角，與圖鑑同一組。
  static const _angles = [-3.0, 3.0, 2.0, -2.0];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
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
                    ? _FavoriteCell(pose: poses[j], angle: _angles[j % 4])
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
    }
    return ListView(
      key: FavoritesKeys.list,
      padding: EdgeInsets.fromLTRB(
        PoseGoSpace.gutter,
        PoseGoSpace.lg,
        PoseGoSpace.gutter,
        bottomInset + PoseGoSpace.xl,
      ),
      children: rows,
    );
  }
}

class _FavoriteCell extends StatelessWidget {
  const _FavoriteCell({required this.pose, required this.angle});

  final Pose pose;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        PoseSticker(
          key: FavoritesKeys.pose(pose.slug),
          pose: pose,
          angle: angle,
          onTap: () => context.push(Routes.poseDetail(pose.slug)),
        ),
        Positioned(
          top: PoseGoSpace.sm,
          right: PoseGoSpace.sm,
          child: FavoriteButton(slug: pose.slug),
        ),
      ],
    );
  }
}
