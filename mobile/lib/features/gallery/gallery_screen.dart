import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// 姿勢圖鑑：目前沒有內容，只顯示空狀態。
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: ScreenKeys.gallery,
      appBar: AppBar(title: Text(l10n.galleryTitle)),
      body: EmptyState(
        icon: Icons.collections_outlined,
        title: l10n.galleryEmptyTitle,
        body: l10n.galleryEmptyBody,
      ),
    );
  }
}
