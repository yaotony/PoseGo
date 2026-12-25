import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../l10n/app_localizations.dart';

/// 首頁骨架。#2 會以「行李箱貼紙」方向取代這個版面。
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      key: ScreenKeys.home,
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(l10n.homeTitle, style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(l10n.homeSubtitle, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () => context.push(Routes.captureOnboarding),
              icon: const Icon(Icons.photo_camera),
              label: Text(l10n.homeStartCapture),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => context.go(Routes.gallery),
              icon: const Icon(Icons.collections_outlined),
              label: Text(l10n.homeBrowseGallery),
            ),
          ],
        ),
      ),
    );
  }
}
