import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/sticker_card.dart';
import 'pose.dart';
import 'pose_copy.dart';
import 'pose_photo.dart';

/// 一張姿勢貼紙：白色模切邊、單一飽和填色、示範照、姿勢名與規格字。
///
/// 首頁貼紙堆與圖鑑網格共用。
class PoseSticker extends StatelessWidget {
  const PoseSticker({
    super.key,
    required this.pose,
    required this.onTap,
    this.angle = 0,
  });

  final Pose pose;
  final VoidCallback onTap;
  final double angle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    final fg = pose.tone.foreground(p);
    final title = PoseCopy.forPose(l10n, pose).name;
    return StickerCard.tone(
      tone: pose.tone,
      palette: p,
      angle: angle,
      edgeWidth: PoseGoSticker.edgeLarge,
      padding: const EdgeInsets.fromLTRB(
        PoseGoSpace.sm,
        PoseGoSpace.sm,
        PoseGoSpace.sm,
        PoseGoSpace.md,
      ),
      onTap: onTap,
      semanticLabel: l10n.poseStickerSemantics(
        title,
        pose.difficulty.label(l10n),
        pose.gender.label(l10n),
        pose.people,
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(PoseGoRadius.photo),
            child: AspectRatio(
              aspectRatio: 112 / 132,
              child: PosePhoto(pose: pose),
            ),
          ),
          const SizedBox(height: PoseGoSpace.sm),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall!.copyWith(color: fg),
          ),
          const SizedBox(height: 2),
          Text(
            pose.spec(l10n).toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.spec.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}
