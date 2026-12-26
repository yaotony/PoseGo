import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../core/di/app_services.dart';
import '../../core/membership/membership_policy.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_copy.dart';
import '../../shared/poses/pose_filter.dart';
import '../../shared/poses/pose_gestures.dart';
import '../../shared/poses/pose_landmark_overlay.dart';
import '../../shared/poses/pose_landmarks.dart';
import '../../shared/poses/pose_photo.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/poses/pose_source_banner.dart';
import '../../shared/poses/pose_sticker.dart';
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
  static const landmarkOverlay = Key('poseDetail.landmarkOverlay');
  static Key zoom(BodyPart part) => Key('poseDetail.zoom.${part.name}');
  static const framingOverlay = Key('poseDetail.framingOverlay');
  static const body = Key('poseDetail.section.body');
  static const gestures = Key('poseDetail.section.gestures');
  static Key gesture(String slug) => Key('poseDetail.gesture.$slug');
  static const camera = Key('poseDetail.section.camera');
  static const framing = Key('poseDetail.section.framing');
  static const framingTip = Key('poseDetail.framingTip');
  static const framingGuide = Key('poseDetail.framingGuide');
  static const safety = Key('poseDetail.section.safety');
  static const capture = Key('poseDetail.capture');
  static const notFound = Key('poseDetail.notFound');
  static const loading = Key('poseDetail.loading');
}

/// 姿勢詳情：示範照大圖、姿勢名與規格、四段說明（身體部位、相機擺位、構圖、安全），
/// 以及底部紅色主要動作「用這個姿勢拍」。找不到姿勢時顯示空狀態。
///
/// 內容來自目前的姿勢資料來源（[PoseSourceScope]）：本機 catalog 直接顯示；API 來源先顯示
/// 載入中，取到詳情才顯示內容，取不到時退回本機內容並在頂部提示。
class PoseDetailScreen extends StatefulWidget {
  const PoseDetailScreen({super.key, required this.poseId});

  /// 示範照關鍵點（#81）。測試可換成讀不到資產的 store 驗證退回路徑。
  static PoseLandmarksStore landmarksStore = PoseLandmarksStore();

  final String poseId;

  @override
  State<PoseDetailScreen> createState() => _PoseDetailScreenState();
}

class _PoseDetailScreenState extends State<PoseDetailScreen> {
  /// 列表裡的姿勢（可能只有摘要）。
  Pose? _base;

  /// 完整內容；API 詳情載入中為 null。
  Pose? _resolved;

  /// 已經記進「最近使用」的姿勢 id（同一頁只記一次）。
  String? _recordedId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final source = PoseSourceScope.of(context);
    final base = source.byId(widget.poseId);
    _recordOpened(base);
    // 來源只是改了提示或載入狀態時，姿勢物件不變，不重新取詳情。
    if (identical(base, _base) && _resolved != null) return;
    if (identical(base, _base) && base == null) return;
    _base = base;
    _resolve(source, base);
  }

  @override
  void didUpdateWidget(PoseDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.poseId != widget.poseId) {
      final source = PoseSourceScope.of(context);
      _base = source.byId(widget.poseId);
      _recordOpened(_base);
      _resolve(source, _base);
    }
  }

  /// 開啟過就記進「最近使用」；等第一個 frame 後再寫，避免在 build 期間通知監聽者。
  void _recordOpened(Pose? base) {
    if (base == null || _recordedId == widget.poseId) return;
    _recordedId = widget.poseId;
    final id = widget.poseId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppServicesScope.of(context).poseCollection.recordOpened(id);
    });
  }

  void _resolve(PoseSourceController source, Pose? base) {
    if (base == null) {
      _resolved = null;
      return;
    }
    if (base.remoteId == null || source.mode != PoseSourceMode.api) {
      _resolved = base;
      return;
    }
    _resolved = null;
    source.detail(base).then((full) {
      if (!mounted || !identical(_base, base)) return;
      setState(() => _resolved = full);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final base = _base;
    final pose = _resolved;
    final Widget body;
    if (base == null) {
      body = EmptyState(
        key: PoseDetailKeys.notFound,
        icon: Icons.accessibility_new,
        title: l10n.poseDetailEmptyTitle,
        body: l10n.poseDetailEmptyBody(widget.poseId),
      );
    } else if (pose == null) {
      body = Center(
        key: PoseDetailKeys.loading,
        child: Semantics(
          liveRegion: true,
          label: l10n.poseSourceDetailLoading,
          child: const CircularProgressIndicator(),
        ),
      );
    } else {
      body = _PoseDetailBody(pose: pose);
    }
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
      body: Column(
        children: [
          const PoseSourceBanner(),
          Expanded(child: body),
        ],
      ),
      bottomNavigationBar: base == null
          ? null
          : _CaptureBar(pose: pose ?? base),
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
    final copy = PoseCopy.forPose(l10n, pose);
    final people = pose.gender == PoseGender.female
        ? PeopleFilter.soloFemale.label(l10n)
        : pose.gender == PoseGender.male
        ? PeopleFilter.soloMale.label(l10n)
        : l10n.poseDetailPeople(pose.people);
    // 多人姿勢（手勢本身除外）下方推薦可搭配的手勢（#103）。
    final gestures = PoseGestures.suggestionsFor(pose);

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
          child: _BodyInstructions(pose: pose, body: copy.body),
        ),
        if (gestures.isNotEmpty) ...[
          const SizedBox(height: PoseGoSpace.lg),
          _Section(
            key: PoseDetailKeys.gestures,
            icon: Icons.back_hand_outlined,
            title: l10n.poseDetailSectionGesture,
            child: _GestureSuggestions(gestures: gestures),
          ),
        ],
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

/// 可搭配手勢（#103）：3 張手勢貼紙，點了進該手勢的詳情；會員專屬的手勢點了進訂閱頁，
/// 與圖鑑、首頁的行為一致。
class _GestureSuggestions extends StatelessWidget {
  const _GestureSuggestions({required this.gestures});

  final List<Pose> gestures;

  @override
  Widget build(BuildContext context) {
    final gate = AppServicesScope.of(context).membership;
    return ListenableBuilder(
      listenable: gate,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < gestures.length; i++) ...[
            if (i > 0) const SizedBox(width: PoseGoSpace.sm),
            Expanded(
              child: Builder(
                builder: (context) {
                  final gesture = gestures[i];
                  final locked = !MembershipPolicy.isPoseUnlocked(
                    gesture.slug,
                    gate,
                  );
                  return PoseSticker(
                    key: PoseDetailKeys.gesture(gesture.slug),
                    pose: gesture,
                    locked: locked,
                    onTap: () => context.push(
                      locked
                          ? Routes.membership
                          : Routes.poseDetail(gesture.slug),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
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
        _FramingOverlay(pose: pose),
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

/// 身體部位指示（#81）：有關鍵點時用示範照疊骨架，五個部位各附局部放大；
/// 沒有關鍵點（偵測失敗或缺圖）時退回通用火柴人（沿用拍攝畫面的 [PoseSkeletonPainter]）。
class _BodyInstructions extends StatelessWidget {
  const _BodyInstructions({required this.pose, required this.body});

  final Pose pose;
  final PoseBodyCopy body;

  static const _parts = [
    BodyPart.head,
    BodyPart.shoulders,
    BodyPart.hands,
    BodyPart.waist,
    BodyPart.legs,
  ];

  String _label(AppLocalizations l10n, BodyPart part) => switch (part) {
    BodyPart.head => l10n.bodyPartHead,
    BodyPart.shoulders => l10n.bodyPartShoulders,
    BodyPart.hands => l10n.bodyPartHands,
    BodyPart.waist => l10n.bodyPartWaist,
    BodyPart.legs => l10n.bodyPartLegs,
  };

  String _text(BodyPart part) => switch (part) {
    BodyPart.head => body.head,
    BodyPart.shoulders => body.shoulders,
    BodyPart.hands => body.hands,
    BodyPart.waist => body.waist,
    BodyPart.legs => body.legs,
  };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PoseLandmarks?>(
      future: PoseDetailScreen.landmarksStore.of(pose.slug),
      initialData: PoseDetailScreen.landmarksStore.cachedOf(pose.slug),
      builder: (context, snapshot) {
        final landmarks = snapshot.data;
        if (landmarks == null) return _fallback(context);
        return _withLandmarks(context, landmarks);
      },
    );
  }

  Widget _withLandmarks(BuildContext context, PoseLandmarks landmarks) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final photo = Image.asset(pose.imageAsset, fit: BoxFit.fill);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: Semantics(
              image: true,
              label: l10n.poseDetailSkeletonSemantics,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PoseGoRadius.photo),
                child: AspectRatio(
                  aspectRatio: PosePhoto.aspectRatio,
                  child: CustomPaint(
                    key: PoseDetailKeys.landmarkOverlay,
                    foregroundPainter: PoseLandmarkPainter(
                      landmarks: landmarks,
                      color: p.stickerYellow,
                    ),
                    child: PosePhoto(pose: pose, fit: BoxFit.fill),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: PoseGoSpace.md),
        for (var i = 0; i < _parts.length; i++) ...[
          if (i > 0) const SizedBox(height: PoseGoSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(PoseGoRadius.photo),
                child: Builder(
                  builder: (context) {
                    final region = landmarks.regionOf(_parts[i]);
                    if (region == null) {
                      return Container(
                        width: 76,
                        height: 76,
                        color: p.mutedSurface,
                      );
                    }
                    return PoseRegionZoom(
                      key: PoseDetailKeys.zoom(_parts[i]),
                      image: photo,
                      region: region,
                      imageAspect: PosePhoto.aspectRatio,
                    );
                  },
                ),
              ),
              const SizedBox(width: PoseGoSpace.md),
              Expanded(
                child: _BodyPartLine(
                  label: _label(l10n, _parts[i]),
                  text: _text(_parts[i]),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _fallback(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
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
              for (var i = 0; i < _parts.length; i++) ...[
                if (i > 0) const SizedBox(height: PoseGoSpace.sm),
                _BodyPartLine(
                  label: _label(l10n, _parts[i]),
                  text: _text(_parts[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 構圖輔助（#81）：示範照疊九宮格、建議的畫面下緣（虛線）與水平線位置（實線），
/// 下面一行圖例與相機高度。沒有關鍵點時不顯示。
class _FramingOverlay extends StatelessWidget {
  const _FramingOverlay({required this.pose});

  final Pose pose;

  static const _horizonScenes = {
    PoseScene.beach,
    PoseScene.mountain,
    PoseScene.landmark,
    PoseScene.other,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = context.palette;
    return FutureBuilder<PoseLandmarks?>(
      future: PoseDetailScreen.landmarksStore.of(pose.slug),
      initialData: PoseDetailScreen.landmarksStore.cachedOf(pose.slug),
      builder: (context, snapshot) {
        final lm = snapshot.data;
        if (lm == null) return const SizedBox.shrink();
        double? cutY;
        if (pose.framing == PoseFraming.full) {
          final feet = lm.feetBottom;
          if (feet != null) cutY = (feet + 0.04).clamp(0.0, 0.995);
        } else {
          final hip = lm.hipY, knee = lm.kneeY;
          if (hip != null) {
            cutY = knee != null ? hip + (knee - hip) * 0.5 : hip + 0.08;
          }
        }
        final showHorizon = _horizonScenes.contains(pose.scene);
        final legend = [
          if (cutY != null) l10n.poseDetailFramingLegendCut,
          if (showHorizon) l10n.poseDetailFramingLegendHorizon,
          l10n.poseDetailFramingAngle(pose.cameraAngle.label(l10n)),
        ].join('　');
        return Padding(
          padding: const EdgeInsets.only(bottom: PoseGoSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(PoseGoRadius.photo),
                    child: AspectRatio(
                      aspectRatio: PosePhoto.aspectRatio,
                      child: CustomPaint(
                        key: PoseDetailKeys.framingOverlay,
                        foregroundPainter: FramingGuidePainter(
                          gridColor: Colors.white.withValues(alpha: 0.7),
                          lineColor: p.stickerMint,
                          cutY: cutY,
                          showHorizon: showHorizon,
                        ),
                        child: PosePhoto(pose: pose, fit: BoxFit.fill),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: PoseGoSpace.xs),
              Text(
                legend,
                style: theme.textTheme.bodySmall!.copyWith(color: p.ink),
              ),
            ],
          ),
        );
      },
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
    final gate = AppServicesScope.of(context).membership;
    return ListenableBuilder(
      listenable: gate,
      builder: (context, _) => _buildBar(
        context,
        l10n,
        p,
        locked: !MembershipPolicy.isPoseUnlocked(pose.slug, gate),
      ),
    );
  }

  Widget _buildBar(
    BuildContext context,
    AppLocalizations l10n,
    PoseGoPalette p, {
    required bool locked,
  }) {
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
          // 會員閘門（#96）：從收藏、最近開啟、deep link 進來都會經過這裡，
          // 所以只要擋這一個地方；鎖住的姿勢改成「加入會員」。
          onPressed: locked
              ? () => context.push(Routes.membership)
              : () => openCapture(context, poseId: pose.slug),
          icon: Icon(locked ? Icons.lock_rounded : Icons.photo_camera_rounded),
          label: Text(
            locked ? l10n.poseDetailCaptureLocked : l10n.poseDetailCapture,
          ),
        ),
      ),
    );
  }
}
