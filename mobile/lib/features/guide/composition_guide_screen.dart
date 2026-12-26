import 'package:flutter/material.dart';

import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/guides/composition_guide.dart';
import '../../shared/guides/composition_guide_images.dart';
import '../../shared/widgets/sticker_card.dart';

/// 構圖指南元件的 key，測試用。
abstract final class CompositionGuideKeys {
  static const intro = Key('compositionGuide.intro');
  static Key section(String id) => Key('compositionGuide.section.$id');
  static Key tipImages(String id, int i) =>
      Key('compositionGuide.images.$id.$i');
}

/// 構圖指南：景別與裁切位置、八種構圖法、相機高低角度、顏色搭配、常見錯誤、直拍橫拍（#66）。
/// 內容由 [CompositionGuide.of] 依語系提供；每段一張白色貼紙，技巧列在貼紙內。
class CompositionGuideScreen extends StatelessWidget {
  const CompositionGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final guide = CompositionGuide.of(l10n);
    return Scaffold(
      key: ScreenKeys.compositionGuide,
      appBar: AppBar(title: Text(l10n.compositionGuideTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          PoseGoSpace.gutter,
          PoseGoSpace.sm,
          PoseGoSpace.gutter,
          PoseGoSpace.xl,
        ),
        children: [
          Semantics(
            header: true,
            child: Text(guide.title, style: theme.textTheme.headlineMedium),
          ),
          const SizedBox(height: PoseGoSpace.sm),
          Text(
            guide.intro,
            key: CompositionGuideKeys.intro,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: PoseGoSpace.xl),
          for (var i = 0; i < guide.sections.length; i++) ...[
            if (i > 0) const SizedBox(height: PoseGoSpace.lg),
            _GuideSectionCard(index: i + 1, section: guide.sections[i]),
          ],
        ],
      ),
    );
  }
}

/// 一段指南：編號規格字＋標題、開場一句、技巧清單。文字多的貼紙不旋轉。
class _GuideSectionCard extends StatelessWidget {
  const _GuideSectionCard({required this.index, required this.section});

  final int index;
  final GuideSection section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    return StickerCard(
      key: CompositionGuideKeys.section(section.id),
      padding: const EdgeInsets.fromLTRB(
        PoseGoSpace.lg,
        PoseGoSpace.md,
        PoseGoSpace.lg,
        PoseGoSpace.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            index.toString().padLeft(2, '0'),
            style: context.type.spec.copyWith(fontSize: 13),
          ),
          const SizedBox(height: PoseGoSpace.xs),
          Semantics(
            header: true,
            child: Text(section.title, style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: PoseGoSpace.xs),
          Text(
            section.intro,
            style: theme.textTheme.bodySmall!.copyWith(color: p.ink),
          ),
          const SizedBox(height: PoseGoSpace.md),
          for (var i = 0; i < section.tips.length; i++) ...[
            if (i > 0) const SizedBox(height: PoseGoSpace.md),
            _TipLine(tip: section.tips[i]),
            if (!guideImagesFor(section.id, i).isEmpty) ...[
              const SizedBox(height: PoseGoSpace.sm),
              _TipImages(
                key: CompositionGuideKeys.tipImages(section.id, i),
                images: guideImagesFor(section.id, i),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TipLine extends StatelessWidget {
  const _TipLine({required this.tip});

  final GuideTip tip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '${tip.title}  ', style: theme.textTheme.labelLarge),
          TextSpan(text: tip.body, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// 一條技巧的範例圖：並排的示範圖，與「✗ 避免／✓ 這樣拍」對照組（#77）。
class _TipImages extends StatelessWidget {
  const _TipImages({super.key, required this.images});

  final GuideImages images;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (images.images.isNotEmpty)
          _ImageRow(paths: images.images, labels: const []),
        for (final pair in images.pairs) ...[
          if (images.images.isNotEmpty || pair != images.pairs.first)
            const SizedBox(height: PoseGoSpace.sm),
          _ImageRow(
            paths: [pair.bad, pair.good],
            labels: [l10n.guideBad, l10n.guideGood],
          ),
        ],
      ],
    );
  }
}

/// 一列最多兩張圖，等寬並排，各自保留原本的長寬比；有標籤時標在圖下方。
class _ImageRow extends StatelessWidget {
  const _ImageRow({required this.paths, required this.labels});

  final List<String> paths;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < paths.length; i++) ...[
          if (i > 0) const SizedBox(width: PoseGoSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(PoseGoRadius.photo),
                  child: Image.asset(
                    paths[i],
                    fit: BoxFit.contain,
                    semanticLabel: labels.length > i ? labels[i] : null,
                  ),
                ),
                if (labels.length > i) ...[
                  const SizedBox(height: PoseGoSpace.xs),
                  Text(
                    labels[i],
                    style: theme.textTheme.labelLarge!.copyWith(
                      color: i == 0 ? p.stickerRed : p.ink,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (paths.length == 1) const Spacer(),
      ],
    );
  }
}
