import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../features/capture/capture_overlays.dart';
import '../../l10n/app_localizations.dart';
import 'pose.dart';
import 'pose_copy.dart';

/// 姿勢示範照（合成）。檔案還沒到時顯示貼紙填色的佔位（骨架小人＋姿勢名），不會崩潰。
///
/// 示範照由 owner 分批產生，`tool/poses/sync_pose_assets.py` 同步進
/// `mobile/assets/poses/`；程式只認 [Pose.imageAsset]，缺圖由 errorBuilder 接手。
class PosePhoto extends StatelessWidget {
  const PosePhoto({super.key, required this.pose, this.fit = BoxFit.cover});

  /// 示範照一律直式 2:3（832×1248），疊圖與局部放大依此比例計算。
  static const aspectRatio = 2 / 3;

  final Pose pose;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      pose.imageAsset,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => PosePhotoPlaceholder(
        tone: pose.tone,
        name: PoseCopy.forPose(AppLocalizations.of(context), pose).name,
      ),
    );
  }
}

/// 缺圖佔位：比貼紙填色淺一階的底，中間是墨色的骨架小人，下方是姿勢名與
/// 「示範照準備中」。
///
/// 空間小（貼紙裡的照片，高度不到 [_roomyHeight]）時不重複姿勢名（貼紙下方已有），
/// 只留骨架與一行規格字；大圖（姿勢詳情）才顯示姿勢名。
class PosePhotoPlaceholder extends StatelessWidget {
  const PosePhotoPlaceholder({super.key, required this.tone, this.name});

  final StickerTone tone;

  /// 姿勢名；null 時只顯示骨架與說明。
  final String? name;

  static const placeholderKey = Key('posePhoto.placeholder');
  static const _roomyHeight = 240.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // 底色比貼紙填色淺一階，葡萄紫的白色前景在淺底上對比不足，佔位一律用墨色。
    final fg = p.ink;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ColoredBox(
      key: placeholderKey,
      color: Color.lerp(tone.fill(p), p.stickerEdge, 0.35)!,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final roomy = constraints.maxHeight >= _roomyHeight;
          final skeleton = AspectRatio(
            aspectRatio:
                PoseSkeletonPainter.designSize.width /
                PoseSkeletonPainter.designSize.height,
            child: CustomPaint(
              painter: PoseSkeletonPainter(
                color: fg.withValues(alpha: 0.75),
                shadowColor: Colors.transparent,
              ),
            ),
          );
          return Padding(
            padding: const EdgeInsets.all(PoseGoSpace.sm),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: FractionallySizedBox(
                    widthFactor: roomy ? 0.36 : 0.42,
                    child: skeleton,
                  ),
                ),
                SizedBox(height: roomy ? PoseGoSpace.lg : PoseGoSpace.xs),
                if (roomy && name != null) ...[
                  Text(
                    name!,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge!.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: PoseGoSpace.xs),
                ],
                Text(
                  l10n.posePhotoPending.toUpperCase(),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.spec.copyWith(
                    color: fg.withValues(alpha: 0.8),
                    fontSize: roomy ? 13 : 10,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
