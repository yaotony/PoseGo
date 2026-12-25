import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../l10n/app_localizations.dart';

/// 底部分頁列各項目的 key，測試用。
abstract final class NavKeys {
  static const home = Key('nav.home');
  static const gallery = Key('nav.gallery');
  static const capture = Key('nav.capture');
  static const favorites = Key('nav.favorites');
  static const me = Key('nav.me');
}

/// 有底部分頁列的外框。
///
/// 分頁列有五個項目：首頁、圖鑑、拍攝（中央）、收藏、我的。中央的拍攝是動作而不是
/// 分頁：按下後開啟全螢幕的腳架拍攝流程，其他四個對應 [navigationShell] 的分支。
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// 分頁列中央拍攝項目的位置。
  static const captureIndex = 2;

  static int _destinationForBranch(int branch) =>
      branch < captureIndex ? branch : branch + 1;

  static int _branchForDestination(int destination) =>
      destination < captureIndex ? destination : destination - 1;

  void _onDestinationSelected(BuildContext context, int destination) {
    if (destination == captureIndex) {
      context.push(Routes.captureOnboarding);
      return;
    }
    final branch = _branchForDestination(destination);
    navigationShell.goBranch(
      branch,
      initialLocation: branch == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _destinationForBranch(navigationShell.currentIndex),
        onDestinationSelected: (i) => _onDestinationSelected(context, i),
        destinations: [
          NavigationDestination(
            key: NavKeys.home,
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.navHome,
          ),
          NavigationDestination(
            key: NavKeys.gallery,
            icon: const Icon(Icons.collections_outlined),
            selectedIcon: const Icon(Icons.collections),
            label: l10n.navGallery,
          ),
          NavigationDestination(
            key: NavKeys.capture,
            icon: const Icon(Icons.photo_camera_outlined),
            selectedIcon: const Icon(Icons.photo_camera),
            label: l10n.navCapture,
          ),
          NavigationDestination(
            key: NavKeys.favorites,
            icon: const Icon(Icons.favorite_outline),
            selectedIcon: const Icon(Icons.favorite),
            label: l10n.navFavorites,
          ),
          NavigationDestination(
            key: NavKeys.me,
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: l10n.navMe,
          ),
        ],
      ),
    );
  }
}
