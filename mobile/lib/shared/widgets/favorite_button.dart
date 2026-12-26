import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import 'sticker_card.dart';

/// 收藏按鈕的 key，測試用。
abstract final class FavoriteKeys {
  static Key button(String slug) => Key('favorite.$slug');
}

/// 收藏切換鈕：白色圓形小貼紙，愛心空心／實心。
///
/// 狀態來自 [AppServices.poseCollection]，所以詳情、圖鑑、收藏頁的同一個姿勢會同步。
/// 觸控範圍約 48×48；已收藏用墨色實心愛心（紅色只留給快門）。
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = AppServicesScope.of(context).poseCollection;
    final p = context.palette;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final on = store.isFavorite(slug);
        return StickerCard(
          key: FavoriteKeys.button(slug),
          shape: BoxShape.circle,
          elevation: StickerElevation.low,
          padding: const EdgeInsets.all(10),
          semanticLabel: on ? l10n.favoriteRemove : l10n.favoriteAdd,
          onTap: () => store.toggleFavorite(slug),
          child: Icon(
            on ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
            size: 22,
            color: on ? p.ink : p.inkMuted,
          ),
        );
      },
    );
  }
}
