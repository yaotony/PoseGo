import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../core/di/app_services.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_catalog.dart';
import '../../shared/poses/pose_copy.dart';
import '../../shared/poses/pose_filter.dart';
import '../../shared/poses/pose_photo.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/favorite_button.dart';
import '../../shared/widgets/sticker_card.dart';
import '../capture/capture_entry.dart';
import '../capture/capture_overlays.dart';

/// 姿勢詳情元件的 key，測試用。
abstract final class PoseDetailKeys {
  static const photo = Key('poseDetail.photo');
  static const name = Key('poseDetail.name');
  static const skeleton = Key('poseDetail.skeleton');
  static const body = Key('poseDetail.section.body');
  static const camera = Key('poseDetail.section.camera');
  static const framing = Key('poseDetail.section.framing');
  static const framingTip = Key('poseDetail.framingTip');
  static const framingGuide = Key('poseDetail.framingGuide');
  static const safety = Key('poseDetail.section.safety');
  static const capture = Key('poseDetail.capture');
  static const notFound = Key('poseDetail.notFound');
}

/// 姿勢詳情：示範照大圖、姿勢名與規格、四段說明（身體部位、相機擺位、構圖、安全），
/// 以及底部紅色主要動作「用這個姿勢拍」。找不到姿勢時顯示空狀態。
class PoseDetailScreen extends StatefulWidget {
  const PoseDetailScreen({super.key, required this.poseId});

  final String poseId;

  @override
  State<PoseDetailScreen> createState() => _PoseDetailScreenState();
}

class _PoseDetailScreenState extends State<PoseDetailScreen> {
  String get poseId => widget.poseId;

  @override
  void initState() {
    super.initState();
    // 開啟過就記進「最近使用」；等第一個 frame 後再寫，避免在 build 期間通知監聽者。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || PoseCatalog.byId(poseId) == null) return;
      AppServicesScope.of(context).poseCollection.recordOpened(poseId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pose = PoseCatalog.byId(poseId);
    return Scaffold(
      key: ScreenKeys.poseDetail,
      appBar: AppBar(
        title: Text(l10n.poseDetailTitle),
        actions: [
          if (pose != null) ...[
            FavoriteButton(slug: pose.slug),
            const SizedBox(width: PoseGoSpace.sm),
          ],
        ],
      ),
      body: pose == null
          ? EmptyState(
              key: PoseDetailKeys.notFound,
              icon: Icons.accessibility_new,
              title: l10n.poseDetailEmptyTitle,
              body: l10n.poseDetailEmptyBody(poseId),
            )
          : _PoseDetailBody(pose: pose),
      bottomNavigationBar: pose == null ? null : _CaptureBar(pose: pose),
    );
  }
}

class _PoseDetailBody extends StatelessWidget {
  const _PoseDetailBody({required this.pose});

  final Pose pose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    final copy = PoseCopy.of(l10n, pose.slug);
    final people = pose.gender == PoseGender.female
        ? PeopleFilter.soloFemale.label(l10n)
        : pose.gender == PoseGender.male
        ? PeopleFilter.soloMale.label(l10n)
        : l10n.poseDetailPeople(pose.people);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        PoseGoSpace.gutter,
        PoseGoSpace.sm,
        PoseGoSpace.gutter,
        PoseGoSpace.xl,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: StickerCard.tone(
              key: PoseDetailKeys.photo,
              tone: pose.tone,
              palette: p,
              angle: -2,
              edgeWidth: PoseGoSticker.edgeLarge,
              padding: const EdgeInsets.all(PoseGoSpace.sm),
              semanticLabel: l10n.poseDetailPhotoSemantics(copy.name),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PoseGoRadius.photo),
                child: AspectRatio(
                  aspectRatio: 4 / 5,
                  child: PosePhoto(pose: pose),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: PoseGoSpace.xl),
        Text(
          pose.spec(l10n).toUpperCase(),
          style: context.type.spec.copyWith(fontSize: 13),
        ),
        const SizedBox(height: PoseGoSpace.xs),
        Semantics(
          header: true,
          child: Text(
            copy.name,
            key: PoseDetailKeys.name,
            style: theme.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: PoseGoSpace.md),
        Wrap(
          spacing: PoseGoSpace.sm,
          runSpacing: PoseGoSpace.sm,
          children: [
            _InfoTag(pose.scene.label(l10n)),
            _InfoTag(people),
            _InfoTag(pose.difficulty.label(l10n)),
            _InfoTag(pose.framing.label(l10n)),
          ],
        ),
        const SizedBox(height: PoseGoSpace.sm),
        Text(
          l10n.homeSyntheticNotice,
          style: theme.textTheme.bodySmall!.copyWith(color: p.ink),
        ),
        const SizedBox(height: PoseGoSpace.xl),
        _Section(
          key: PoseDetailKeys.body,
          icon: Icons.accessibility_new_rounded,
          title: l10n.poseDetailSectionBody,
          child: _BodyInstructions(body: copy.body),
        ),
        const SizedBox(height: PoseGoSpace.lg),
        _Section(
          key: PoseDetailKeys.camera,
          icon: Icons.photo_camera_outlined,
          title: l10n.poseDetailSectionCamera,
          child: _Paragraph(copy.camera),
        ),
        const SizedBox(height: PoseGoSpace.lg),
        _Section(
          key: PoseDetailKeys.framing,
          icon: Icons.crop_free_rounded,
          title: l10n.poseDetailSectionFraming,
          child: _FramingNotes(pose: pose, copy: copy),
        ),
        const SizedBox(height: PoseGoSpace.lg),
        _Section(
          key: PoseDetailKeys.safety,
          icon: Icons.health_and_safety_outlined,
          title: l10n.poseDetailSectionSafety,
          child: _Paragraph(copy.safety),
        ),
      ],
    );
  }
}

/// 規格小標籤：白色小貼紙、不旋轉、不可點（純資訊不用飽和色）。
class _InfoTag extends StatelessWidget {
  const _InfoTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return StickerCard(
      showEdge: false,
      borderRadius: PoseGoRadius.chip,
      elevation: StickerElevation.low,
      padding: const EdgeInsets.symmetric(
        horizontal: PoseGoSpace.md,
        vertical: PoseGoSpace.xs + 2,
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelMedium),
    );
  }
}

/// 一段說明：白色貼紙，標題用 Archivo 規格字（中文退回 Noto Sans TC）。
class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // 文字多的說明貼紙不旋轉：旋轉的長段落在強光下難讀，傾斜留給大圖與姿勢卡。
    return StickerCard(
      padding: const EdgeInsets.fromLTRB(
        PoseGoSpace.lg,
        PoseGoSpace.md,
        PoseGoSpace.lg,
        PoseGoSpace.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Row(
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: PoseGoSpace.sm),
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: context.type.spec.copyWith(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: PoseGoSpace.md),
          child,
        ],
      ),
    );
  }
}

/// 構圖提示：姿勢自己的文案，加上依全身／半身的裁切提醒與通往構圖指南的連結（#66）。
class _FramingNotes extends StatelessWidget {
  const _FramingNotes({required this.pose, required this.copy});

  final Pose pose;
  final PoseCopy copy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    final tip = switch (pose.framing) {
      PoseFraming.full => l10n.poseDetailFramingTipFull,
      PoseFraming.half => l10n.poseDetailFramingTipHalf,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Paragraph(copy.framing),
        const SizedBox(height: PoseGoSpace.md),
        Container(
          key: PoseDetailKeys.framingTip,
          width: double.infinity,
          padding: const EdgeInsets.all(PoseGoSpace.md),
          decoration: BoxDecoration(
            color: p.mutedSurface,
            borderRadius: BorderRadius.circular(PoseGoRadius.photo),
          ),
          child: Text(
            tip,
            style: theme.textTheme.bodySmall!.copyWith(color: p.ink),
          ),
        ),
        const SizedBox(height: PoseGoSpace.xs),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: PoseDetailKeys.framingGuide,
            onPressed: () => context.push(Routes.compositionGuide),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: Text(l10n.poseDetailFramingGuide),
          ),
        ),
      ],
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodyMedium);
}

/// 身體部位指示：左邊骨架示意（沿用拍攝畫面的 [PoseSkeletonPainter]），右邊頭／肩／手／腰／腿。
class _BodyInstructions extends StatelessWidget {
  const _BodyInstructions({required this.body});

  final PoseBodyCopy body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final parts = [
      (l10n.bodyPartHead, body.head),
      (l10n.bodyPartShoulders, body.shoulders),
      (l10n.bodyPartHands, body.hands),
      (l10n.bodyPartWaist, body.waist),
      (l10n.bodyPartLegs, body.legs),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          image: true,
          label: l10n.poseDetailSkeletonSemantics,
          child: Container(
            width: 76,
            padding: const EdgeInsets.all(PoseGoSpace.sm),
            decoration: BoxDecoration(
              color: p.mutedSurface,
              borderRadius: BorderRadius.circular(PoseGoRadius.photo),
            ),
            child: AspectRatio(
              aspectRatio:
                  PoseSkeletonPainter.designSize.width /
                  PoseSkeletonPainter.designSize.height,
              child: CustomPaint(
                key: PoseDetailKeys.skeleton,
                painter: PoseSkeletonPainter(
                  color: p.ink,
                  shadowColor: Colors.transparent,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: PoseGoSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < parts.length; i++) ...[
                if (i > 0) const SizedBox(height: PoseGoSpace.sm),
                _BodyPartLine(label: parts[i].$1, text: parts[i].$2),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BodyPartLine extends StatelessWidget {
  const _BodyPartLine({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$label  ', style: theme.textTheme.labelLarge),
          TextSpan(text: text, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// 底部主要動作：紅色「用這個姿勢拍」（紅色只給主要動作）。
class _CaptureBar extends StatelessWidget {
  const _CaptureBar({required this.pose});

  final Pose pose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(
        PoseGoSpace.gutter,
        PoseGoSpace.sm,
        PoseGoSpace.gutter,
        PoseGoSpace.lg,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PoseGoRadius.sticker),
          boxShadow: PoseGoShadow.low(p.ink),
        ),
        child: FilledButton.icon(
          key: PoseDetailKeys.capture,
          style: FilledButton.styleFrom(
            backgroundColor: p.primaryAction,
            foregroundColor: p.onPrimaryAction,
            textStyle: Theme.of(context).textTheme.titleMedium,
          ),
          onPressed: () => openCapture(context, poseId: pose.slug),
          icon: const Icon(Icons.photo_camera_rounded),
          label: Text(l10n.poseDetailCapture),
        ),
      ),
    );
  }
}
