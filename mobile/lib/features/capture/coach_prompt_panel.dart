import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/pose/coach/coach_cue.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/sticker_card.dart';
import 'auto_countdown_controller.dart';
import 'coach_prompt_controller.dart';
import 'live_pose_coach_controller.dart';

/// 提示區元件的 key，測試用。
abstract final class CoachPromptKeys {
  static const adjust = Key('capture.coach.adjust');
  static const achieved = Key('capture.coach.achieved');
  static const paused = Key('capture.liveCoachPaused');
  static const off = Key('capture.liveCoachOff');
  static const autoCancelled = Key('capture.autoCancelled');
}

/// [CoachCue] 對應的文案（l10n）。清單與規範見 docs/COACH_PROMPT_COPY.md。
String coachCueText(AppLocalizations l10n, CoachCue cue) => switch (cue) {
  CoachCue.raiseLeftArm => l10n.coachCueRaiseLeftArm,
  CoachCue.lowerLeftArm => l10n.coachCueLowerLeftArm,
  CoachCue.raiseRightArm => l10n.coachCueRaiseRightArm,
  CoachCue.lowerRightArm => l10n.coachCueLowerRightArm,
  CoachCue.straightenLeftElbow => l10n.coachCueStraightenLeftElbow,
  CoachCue.bendLeftElbow => l10n.coachCueBendLeftElbow,
  CoachCue.straightenRightElbow => l10n.coachCueStraightenRightElbow,
  CoachCue.bendRightElbow => l10n.coachCueBendRightElbow,
  CoachCue.liftLeftLeg => l10n.coachCueLiftLeftLeg,
  CoachCue.lowerLeftLeg => l10n.coachCueLowerLeftLeg,
  CoachCue.liftRightLeg => l10n.coachCueLiftRightLeg,
  CoachCue.lowerRightLeg => l10n.coachCueLowerRightLeg,
  CoachCue.straightenLeftKnee => l10n.coachCueStraightenLeftKnee,
  CoachCue.bendLeftKnee => l10n.coachCueBendLeftKnee,
  CoachCue.straightenRightKnee => l10n.coachCueStraightenRightKnee,
  CoachCue.bendRightKnee => l10n.coachCueBendRightKnee,
  CoachCue.widenStance => l10n.coachCueWidenStance,
  CoachCue.narrowStance => l10n.coachCueNarrowStance,
  CoachCue.handsCloser => l10n.coachCueHandsCloser,
  CoachCue.handsApart => l10n.coachCueHandsApart,
  CoachCue.stepIntoFrame => l10n.coachCueStepIntoFrame,
  CoachCue.poseMatched => l10n.coachCuePoseMatched,
};

/// 拍攝畫面左下、控制列上方的提示區（DESIGN.md「Coach Prompt」）。
///
/// 同時只顯示一條：即時教練暫停／關閉時顯示說明；否則顯示 [CoachPromptController.cue]
/// ——要調整＝紅色貼紙、姿勢到位＝薄荷色貼紙加勾號；沒有提示時不佔畫面。
/// 自動倒數被取消時（[AutoCountdownController.notice]），改顯示黃色貼紙說明原因
/// （黃色＝現在這一步），優先於其他提示，過幾秒自動消失。
/// 區塊是 live region，提示改變時讀屏會念出來。
class CoachPromptPanel extends StatelessWidget {
  const CoachPromptPanel({
    super.key,
    required this.controller,
    this.autoCountdown,
  });

  final CoachPromptController controller;

  /// 自動倒數；提供時會顯示它的取消原因。
  final AutoCountdownController? autoCountdown;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?autoCountdown]),
      builder: (context, _) {
        final status = controller.status;
        final Widget? child;
        if (autoCountdown?.notice case final notice?) {
          child = _AutoCancelledPrompt(notice: notice);
        } else if (status.isPaused || status == LiveCoachStatus.off) {
          child = LiveCoachStatusCard(status: status);
        } else if (controller.cue case final cue?) {
          child = _CuePrompt(cue: cue);
        } else {
          child = null;
        }
        if (child == null) return const SizedBox.shrink();
        return Semantics(
          liveRegion: true,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(right: PoseGoSpace.gutter),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// 自動倒數被取消的黃色說明貼紙。
class _AutoCancelledPrompt extends StatelessWidget {
  const _AutoCancelledPrompt({required this.notice});

  final AutoCountdownNotice notice;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final text = switch (notice) {
      AutoCountdownNotice.deviated => l10n.captureAutoCancelledDeviated,
      AutoCountdownNotice.coachUnavailable => l10n.captureAutoCancelledCoach,
    };
    return StickerCard(
      key: CoachPromptKeys.autoCancelled,
      fill: p.currentStep,
      angle: -2,
      edgeWidth: PoseGoSticker.edgeSmall,
      borderRadius: PoseGoRadius.stickerSmall,
      elevation: StickerElevation.low,
      padding: const EdgeInsets.symmetric(
        horizontal: PoseGoSpace.md + 2,
        vertical: PoseGoSpace.sm + 2,
      ),
      semanticLabel: text,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_off_outlined, size: 22),
          const SizedBox(width: PoseGoSpace.xs),
          Flexible(
            child: Text(text, style: Theme.of(context).textTheme.titleSmall),
          ),
        ],
      ),
    );
  }
}

class _CuePrompt extends StatelessWidget {
  const _CuePrompt({required this.cue});

  final CoachCue cue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final style = Theme.of(context).textTheme.titleMedium;
    final text = coachCueText(l10n, cue);
    const padding = EdgeInsets.symmetric(
      horizontal: PoseGoSpace.md + 2,
      vertical: PoseGoSpace.sm + 2,
    );
    if (cue.isAchieved) {
      return StickerCard(
        key: CoachPromptKeys.achieved,
        fill: p.achieved,
        angle: 2,
        edgeWidth: PoseGoSticker.edgeSmall,
        borderRadius: PoseGoRadius.stickerSmall,
        elevation: StickerElevation.low,
        padding: padding,
        semanticLabel: l10n.captureCoachAchievedSemantics(text),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(text, style: style)),
            const SizedBox(width: PoseGoSpace.xs),
            const Icon(Icons.check_rounded, size: 22),
          ],
        ),
      );
    }
    return StickerCard.tone(
      key: CoachPromptKeys.adjust,
      tone: StickerTone.red,
      palette: p,
      angle: -2,
      edgeWidth: PoseGoSticker.edgeSmall,
      borderRadius: PoseGoRadius.stickerSmall,
      elevation: StickerElevation.low,
      padding: padding,
      semanticLabel: l10n.captureCoachAdjustSemantics(text),
      child: Text(
        text,
        style: style?.copyWith(color: StickerTone.red.foreground(p)),
      ),
    );
  }
}

/// 即時教練暫停或關閉時的白色說明貼紙（#31 的狀態）：AI 失效時提示區顯示這張，
/// 不出修正提示；拍照照常。
class LiveCoachStatusCard extends StatelessWidget {
  const LiveCoachStatusCard({super.key, required this.status});

  final LiveCoachStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final off = status == LiveCoachStatus.off;
    final title = off ? l10n.captureLiveCoachOff : l10n.captureLiveCoachPaused;
    final detail = switch (status) {
      LiveCoachStatus.tooSlow => l10n.captureLiveCoachPausedSlow,
      LiveCoachStatus.off => l10n.captureLiveCoachOffDetail,
      _ => l10n.captureLiveCoachPausedUnavailable,
    };
    final textTheme = Theme.of(context).textTheme;
    return StickerCard(
      key: off ? CoachPromptKeys.off : CoachPromptKeys.paused,
      angle: -2,
      edgeWidth: PoseGoSticker.edgeSmall,
      borderRadius: PoseGoRadius.stickerSmall,
      elevation: StickerElevation.low,
      padding: const EdgeInsets.symmetric(
        horizontal: PoseGoSpace.md,
        vertical: PoseGoSpace.sm,
      ),
      semanticLabel: '$title\n$detail',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            off ? Icons.visibility_off_outlined : Icons.pause_circle_outline,
            size: 20,
            color: p.ink,
          ),
          const SizedBox(width: PoseGoSpace.xs),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: textTheme.titleSmall),
                Text(detail, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
