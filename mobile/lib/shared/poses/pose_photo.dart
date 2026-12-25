import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../features/capture/capture_overlays.dart';
import 'pose.dart';

/// 姿勢示範照（合成）。檔案還沒到時顯示貼紙填色的佔位（骨架小人），不會崩潰。
///
/// 示範照由 owner 陸續放進 `mobile/assets/poses/`；程式只認 [Pose.imageAsset]。
class PosePhoto extends StatelessWidget {
  const PosePhoto({super.key, required this.pose, this.fit = BoxFit.cover});

  final Pose pose;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      pose.imageAsset,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) =>
          PosePhotoPlaceholder(tone: pose.tone),
    );
  }
}

/// 缺圖佔位：比貼紙填色淺一階的底，中間是前景色的骨架小人。
class PosePhotoPlaceholder extends StatelessWidget {
  const PosePhotoPlaceholder({super.key, required this.tone});

  final StickerTone tone;

  static const placeholderKey = Key('posePhoto.placeholder');

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = tone.foreground(p);
    return ColoredBox(
      key: placeholderKey,
      color: Color.lerp(tone.fill(p), p.stickerEdge, 0.35)!,
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.5,
          child: AspectRatio(
            aspectRatio:
                PoseSkeletonPainter.designSize.width /
                PoseSkeletonPainter.designSize.height,
            child: CustomPaint(
              painter: PoseSkeletonPainter(
                color: fg.withValues(alpha: 0.75),
                shadowColor: Colors.transparent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
