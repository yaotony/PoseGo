import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/sticker_card.dart';
import 'pose_source.dart';

/// 姿勢來源提示元件的 key，測試用。
abstract final class PoseSourceKeys {
  static const loading = Key('poseSource.loading');
  static const fallback = Key('poseSource.fallback');
  static const retry = Key('poseSource.retry');
  static const dismiss = Key('poseSource.dismiss');
  static const toggle = Key('poseSource.toggle');
}

/// 圖鑑與首頁頂部的來源狀態：API 載入中顯示進度，退回本機時顯示提示、「重試」與「關閉」。
/// 沒有事要說時不佔空間。
class PoseSourceBanner extends StatelessWidget {
  const PoseSourceBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = PoseSourceScope.of(context);
    final theme = Theme.of(context);
    final p = context.palette;

    if (source.isLoading) {
      return Padding(
        key: PoseSourceKeys.loading,
        padding: const EdgeInsets.symmetric(
          horizontal: PoseGoSpace.gutter,
          vertical: PoseGoSpace.sm,
        ),
        child: Semantics(
          liveRegion: true,
          label: l10n.poseSourceLoading,
          child: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: PoseGoSpace.md),
              Expanded(
                child: Text(
                  l10n.poseSourceLoading,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final message = switch (source.notice) {
      PoseSourceNotice.none => null,
      PoseSourceNotice.listFallback => l10n.poseSourceFallbackList,
      PoseSourceNotice.detailFallback => l10n.poseSourceFallbackDetail,
    };
    if (message == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PoseGoSpace.gutter,
        vertical: PoseGoSpace.sm,
      ),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: StickerCard(
          key: PoseSourceKeys.fallback,
          showEdge: false,
          elevation: StickerElevation.low,
          padding: const EdgeInsets.all(PoseGoSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.cloud_off_rounded, size: 20, color: p.ink),
                  const SizedBox(width: PoseGoSpace.sm),
                  Expanded(
                    child: Text(message, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: PoseSourceKeys.dismiss,
                    onPressed: source.dismissNotice,
                    child: Text(l10n.poseSourceDismiss),
                  ),
                  if (source.notice == PoseSourceNotice.listFallback)
                    TextButton(
                      key: PoseSourceKeys.retry,
                      onPressed: source.reload,
                      child: Text(l10n.poseSourceRetry),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
