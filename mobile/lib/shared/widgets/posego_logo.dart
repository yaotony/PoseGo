import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../l10n/app_localizations.dart';
import 'sticker_card.dart';

/// 暫定的文字 logo：白色貼紙、逆時針 3°，「姿拍」墨色、「PoseGo」紅色。
///
/// 正式 logo 尚未設計（方向合約 Open decisions），之後換圖時只改這裡。
class PoseGoLogo extends StatelessWidget {
  const PoseGoLogo({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final style = Theme.of(context).textTheme.titleLarge!
        .copyWith(fontSize: 22, height: 1.2);
    return StickerCard(
      angle: -3,
      showEdge: false,
      borderRadius: 14,
      elevation: StickerElevation.low,
      padding: const EdgeInsets.symmetric(
        horizontal: PoseGoSpace.md + 2,
        vertical: PoseGoSpace.sm,
      ),
      semanticLabel: l10n.appTitle,
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: '${l10n.brandWordmarkCjk} '),
            TextSpan(
              text: l10n.brandWordmarkLatin,
              style: TextStyle(color: p.primaryAction),
            ),
          ],
        ),
      ),
    );
  }
}
