import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../capture/capture_entry.dart';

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
/// 分頁列有五個位置：首頁、圖鑑、拍攝（中央）、收藏、我的。中央的拍攝是動作而不是
/// 分頁：凸起的紅色相機鈕，按下後開啟全螢幕拍攝流程；其他四個對應 [navigationShell]
/// 的分支。分頁列是白色圓角浮動條，內容延伸到它後面（[Scaffold.extendBody]）。
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// 分頁列中央拍攝項目的位置。
  static const captureIndex = 2;

  static int _destinationForBranch(int branch) =>
      branch < captureIndex ? branch : branch + 1;

  static int _branchForDestination(int destination) =>
      destination < captureIndex ? destination : destination - 1;

  void _onDestinationSelected(int destination) {
    if (destination == captureIndex) return; // 由凸起的相機鈕處理。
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
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: _FloatingNavBar(
        selectedIndex: _destinationForBranch(navigationShell.currentIndex),
        onDestinationSelected: _onDestinationSelected,
        onCapture: () => openCapture(context),
        destinations: [
          NavigationDestination(
            key: NavKeys.home,
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: l10n.navHome,
          ),
          NavigationDestination(
            key: NavKeys.gallery,
            icon: const Icon(Icons.grid_view_outlined),
            selectedIcon: const Icon(Icons.grid_view_rounded),
            label: l10n.navGallery,
          ),
          // 中央留位給凸起的相機鈕；這一格本身不可選、不朗讀。
          const NavigationDestination(
            enabled: false,
            icon: ExcludeSemantics(child: SizedBox(width: _CaptureButton.size)),
            label: '',
          ),
          NavigationDestination(
            key: NavKeys.favorites,
            icon: const Icon(Icons.favorite_outline_rounded),
            selectedIcon: const Icon(Icons.favorite_rounded),
            label: l10n.navFavorites,
          ),
          NavigationDestination(
            key: NavKeys.me,
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: l10n.navMe,
          ),
        ],
      ),
    );
  }
}

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onCapture,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onCapture;
  final List<Widget> destinations;

  /// 相機鈕凸出分頁列上緣的高度。
  static const _rise = 28.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final barHeight = NavigationBarTheme.of(context).height ?? 70;
    // 浮動條離底部 18（草稿 B）；有 home indicator 時壓進安全區一點，不浪費高度。
    final bottom = math.max(
      MediaQuery.viewPaddingOf(context).bottom - 16,
      PoseGoSpace.floatInset,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PoseGoSpace.floatInset,
        0,
        PoseGoSpace.floatInset,
        bottom,
      ),
      child: SizedBox(
        height: barHeight + _rise,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned.fill(
              top: _rise,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.stickerEdge,
                  borderRadius: BorderRadius.circular(PoseGoRadius.navBar),
                  boxShadow: PoseGoShadow.floating(p.ink),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PoseGoRadius.navBar),
                  // NavigationBar 自帶 SafeArea；浮動條已處理安全區，這裡移除。
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    removeLeft: true,
                    removeRight: true,
                    child: NavigationBar(
                      selectedIndex: selectedIndex,
                      onDestinationSelected: onDestinationSelected,
                      destinations: destinations,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(top: 0, child: _CaptureButton(onPressed: onCapture)),
          ],
        ),
      ),
    );
  }
}

/// 中央凸起的紅色相機鈕：主要動作，紅色只用在這裡與快門。
class _CaptureButton extends StatelessWidget {
  const _CaptureButton({required this.onPressed});

  final VoidCallback onPressed;

  static const size = 66.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.navCapture,
      excludeSemantics: true,
      onTap: onPressed,
      child: Container(
        key: NavKeys.capture,
        width: size,
        height: size,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: p.stickerEdge,
          shape: BoxShape.circle,
          boxShadow: PoseGoShadow.low(p.ink),
        ),
        child: Material(
          color: p.primaryAction,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Icon(
              Icons.photo_camera_outlined,
              color: p.onPrimaryAction,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}
