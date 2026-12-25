import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// 收藏：目前沒有內容，只顯示空狀態。
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: ScreenKeys.favorites,
      appBar: AppBar(title: Text(l10n.favoritesTitle)),
      body: EmptyState(
        icon: Icons.favorite_outline,
        title: l10n.favoritesEmptyTitle,
        body: l10n.favoritesEmptyBody,
      ),
    );
  }
}
