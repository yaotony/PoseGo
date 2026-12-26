import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../core/capture/group_chant.dart';
import '../../core/di/app_services.dart';
import '../../core/membership/membership_policy.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/sticker_card.dart';
import 'auto_countdown_controller.dart';
import 'chant_widgets.dart';
import 'shutter_controller.dart';

/// 拍攝控制元件的 key，測試用。
abstract final class CaptureControlKeys {
  static const timer = Key('capture.timer');
  static const burst = Key('capture.burst');
  static const flip = Key('capture.flip');
  static const shutter = Key('capture.shutter');
  static const settings = Key('capture.settings');
  static const settingsSheet = Key('capture.settingsSheet');
  static const settingsDone = Key('capture.settingsDone');
  static const autoCountdown = Key('capture.autoCountdown');
  static const autoCountdownReason = Key('capture.autoCountdownReason');
  static const countdownBig = Key('capture.countdownBig');
  static const cancelCountdown = Key('capture.cancelCountdown');
  static const shooting = Key('capture.shooting');
}

/// 底部白色控制列（#85）：只有拍攝設定（齒輪）、快門、換鏡頭一列。
/// 倒數秒數、連拍張數與穩定後自動倒數移到 [CaptureSettingsSheet]。
class CaptureControlBar extends StatelessWidget {
  const CaptureControlBar({
    super.key,
    required this.controller,
    required this.onShutter,
    required this.onFlip,
    required this.onOpenSettings,
  });

  final ShutterController controller;
  final VoidCallback onShutter;
  final VoidCallback onFlip;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final bottom = math.max(
      MediaQuery.viewPaddingOf(context).bottom - 16,
      PoseGoSpace.floatInset,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PoseGoSpace.floatInset,
        0,
        PoseGoSpace.floatInset,
        bottom,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.stickerEdge,
          borderRadius: BorderRadius.circular(PoseGoRadius.controlBar),
          boxShadow: PoseGoShadow.floating(p.ink),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            PoseGoSpace.lg,
            PoseGoSpace.sm,
            PoseGoSpace.lg,
            PoseGoSpace.sm,
          ),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final locked = controller.phase != ShutterPhase.idle;
              return Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        key: CaptureControlKeys.settings,
                        tooltip: l10n.captureSettings,
                        onPressed: onOpenSettings,
                        style: IconButton.styleFrom(
                          backgroundColor: p.mutedSurface,
                          minimumSize: const Size.square(52),
                        ),
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ),
                  ),
                  _ShutterButton(onPressed: onShutter),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        key: CaptureControlKeys.flip,
                        tooltip: l10n.captureFlipCamera,
                        onPressed: locked ? null : onFlip,
                        style: IconButton.styleFrom(
                          backgroundColor: p.mutedSurface,
                          minimumSize: const Size.square(52),
                        ),
                        icon: const Icon(Icons.cameraswitch_outlined),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 拍攝設定面板（#85）：倒數秒數（關／3／5／10）、連拍張數、穩定後自動倒數。
/// 倒數中秒數與張數鎖定；用 [showCaptureSettings] 以底部面板開啟。
class CaptureSettingsSheet extends StatelessWidget {
  const CaptureSettingsSheet({
    super.key,
    required this.controller,
    required this.autoCountdown,
  });

  final ShutterController controller;
  final AutoCountdownController autoCountdown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gate = AppServicesScope.of(context).membership;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PoseGoSpace.lg,
          PoseGoSpace.md,
          PoseGoSpace.lg,
          PoseGoSpace.md,
        ),
        child: ListenableBuilder(
          listenable: Listenable.merge([controller, gate]),
          builder: (context, _) {
            final locked = controller.phase != ShutterPhase.idle;
            // 會員閘門（#96）：連拍 3、5 張與自動倒數只給會員；手動倒數秒數不鎖。
            final memberOnly =
                !MembershipPolicy.isAutoCountdownAndBurstUnlocked(gate);
            void openMembership() {
              final router = GoRouter.of(context);
              Navigator.of(context).pop();
              router.push(Routes.membership);
            }

            return Column(
              key: CaptureControlKeys.settingsSheet,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.captureSettings,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      key: CaptureControlKeys.settingsDone,
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.captureSettingsDone),
                    ),
                  ],
                ),
                const SizedBox(height: PoseGoSpace.sm),
                _SegmentRow(
                  label: l10n.captureCountdownLabel,
                  semanticLabel: l10n.captureTimerLabel,
                  child: SegmentedButton<int>(
                    key: CaptureControlKeys.timer,
                    showSelectedIcon: false,
                    segments: [
                      for (final s in ShutterController.secondsOptions)
                        ButtonSegment(
                          value: s,
                          label: Text(
                            s == 0
                                ? l10n.captureTimerOff
                                : l10n.captureTimerSeconds(s),
                          ),
                        ),
                    ],
                    selected: {controller.seconds},
                    onSelectionChanged: locked
                        ? null
                        : (selection) => controller.seconds = selection.single,
                  ),
                ),
                const SizedBox(height: PoseGoSpace.sm),
                _SegmentRow(
                  label: l10n.captureBurstLabel,
                  semanticLabel: l10n.captureBurstSemantics,
                  child: SegmentedButton<int>(
                    key: CaptureControlKeys.burst,
                    showSelectedIcon: false,
                    segments: [
                      for (final n in ShutterController.burstOptions)
                        ButtonSegment(
                          value: n,
                          label: Text(l10n.captureBurstCount(n)),
                          icon: memberOnly && n > MembershipPolicy.freeBurst
                              ? Icon(
                                  Icons.lock_rounded,
                                  size: 14,
                                  semanticLabel:
                                      l10n.membershipRequiredSemantics,
                                )
                              : null,
                        ),
                    ],
                    selected: {controller.burst},
                    onSelectionChanged: locked
                        ? null
                        : (selection) {
                            final n = selection.single;
                            if (memberOnly && n > MembershipPolicy.freeBurst) {
                              openMembership();
                            } else {
                              controller.burst = n;
                            }
                          },
                  ),
                ),
                const SizedBox(height: PoseGoSpace.sm),
                _AutoCountdownToggle(
                  controller: autoCountdown,
                  memberOnly: memberOnly,
                  onMemberOnlyTap: openMembership,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 從底部開啟拍攝設定面板。
Future<void> showCaptureSettings(
  BuildContext context, {
  required ShutterController controller,
  required AutoCountdownController autoCountdown,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (context) => CaptureSettingsSheet(
    controller: controller,
    autoCountdown: autoCountdown,
  ),
);

/// 列首文字加分段按鈕。
class _SegmentRow extends StatelessWidget {
  const _SegmentRow({
    required this.label,
    required this.semanticLabel,
    required this.child,
  });

  final String label;
  final String semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 36,
          child: ExcludeSemantics(
            child: Text(label, style: Theme.of(context).textTheme.labelMedium),
          ),
        ),
        Expanded(
          child: Semantics(label: semanticLabel, child: child),
        ),
      ],
    );
  }
}

/// 紅色圓形快門：白色內圈、墨色外框。手動快門永遠可用。
class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Semantics(
      button: true,
      label: l10n.captureShutterSemantics,
      excludeSemantics: true,
      onTap: onPressed,
      child: Container(
        key: CaptureControlKeys.shutter,
        width: 82,
        height: 82,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: p.stickerEdge,
            shape: BoxShape.circle,
          ),
          child: Material(
            color: p.primaryAction,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: Center(
                child: Text(
                  l10n.captureShutter,
                  style: Theme.of(context).textTheme.titleMedium!
                      .copyWith(color: p.onPrimaryAction),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 自動倒數開關。不能用時（AI 失效、姿勢未審核、即時教練關閉）開關停用並顯示原因。
class _AutoCountdownToggle extends StatelessWidget {
  const _AutoCountdownToggle({
    required this.controller,
    required this.memberOnly,
    required this.onMemberOnlyTap,
  });

  final AutoCountdownController controller;

  /// 會員閘門（#96）：非會員時開關固定是關，點了進訂閱頁。
  final bool memberOnly;
  final VoidCallback onMemberOnlyTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final blocked = controller.unavailable;
        final reasonText = memberOnly
            ? l10n.captureMemberOnly
            : blocked == null
            ? null
            : switch (blocked) {
                AutoCountdownUnavailable.coachOff =>
                  l10n.captureAutoUnavailableCoachOff,
                AutoCountdownUnavailable.coachPaused =>
                  l10n.captureAutoUnavailableCoachPaused,
                AutoCountdownUnavailable.notCoachable =>
                  l10n.captureAutoUnavailableNotCoachable,
              };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MergeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    l10n.captureAutoCountdown,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(width: PoseGoSpace.sm),
                  // 縮小點擊區讓整條控制列在矮螢幕也放得下；開關本身維持標準大小。
                  if (memberOnly)
                    Padding(
                      padding: const EdgeInsets.only(right: PoseGoSpace.xs),
                      child: Icon(
                        Icons.lock_rounded,
                        size: 16,
                        semanticLabel: l10n.membershipRequiredSemantics,
                      ),
                    ),
                  Switch(
                    key: CaptureControlKeys.autoCountdown,
                    value: !memberOnly && controller.enabled && blocked == null,
                    onChanged: memberOnly
                        ? (_) => onMemberOnlyTap()
                        : blocked == null
                        ? (value) => controller.enabled = value
                        : null,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ],
              ),
            ),
            if (reasonText != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  reasonText,
                  key: CaptureControlKeys.autoCountdownReason,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 倒數與連拍進行中蓋在預覽上的畫面。
///
/// 倒數中：畫面中央黃色大圓貼紙（黃色＝現在這一步）顯示剩餘秒數，下方墨色「取消倒數」
/// 大按鈕；拍攝中：顯示「拍攝中 n/N」。閒置時不佔空間。
class CountdownOverlay extends StatelessWidget {
  const CountdownOverlay({
    super.key,
    required this.controller,
    required this.onCancel,
    this.chant,
  });

  final ShutterController controller;

  /// 團體口號（#102）：有的話在倒數大字下方顯示問句與「大家一起喊」。
  final GroupChant? chant;

  /// 按下「取消倒數」。
  final VoidCallback onCancel;

  static const _size = 224.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        switch (controller.phase) {
          case ShutterPhase.idle:
            return const SizedBox.shrink();
          case ShutterPhase.counting:
            return _buildCounting(context);
          case ShutterPhase.capturing:
            return _buildShooting(context);
        }
      },
    );
  }

  Widget _buildCounting(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final seconds = controller.remaining;
    return Align(
      alignment: const Alignment(0, -0.3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: _size,
            child: StickerCard(
              key: CaptureControlKeys.countdownBig,
              fill: p.currentStep,
              shape: BoxShape.circle,
              angle: 6,
              edgeWidth: PoseGoSticker.edgeCountdown,
              padding: EdgeInsets.zero,
              semanticLabel: l10n.captureCountdownBigSemantics(seconds),
              child: Center(
                child: Text(
                  '$seconds',
                  style: context.type.countdown.copyWith(
                    fontSize: seconds >= 10 ? 112 : 136,
                  ),
                ),
              ),
            ),
          ),
          if (chant != null) ...[
            const SizedBox(height: PoseGoSpace.md),
            ChantCountdownCaption(chant: chant!),
          ],
          const SizedBox(height: PoseGoSpace.xl),
          FilledButton.icon(
            key: CaptureControlKeys.cancelCountdown,
            onPressed: onCancel,
            style: FilledButton.styleFrom(
              minimumSize: const Size(200, 56),
              textStyle: Theme.of(context).textTheme.titleMedium,
            ),
            icon: const Icon(Icons.close_rounded),
            label: Text(l10n.captureCancelCountdown),
          ),
        ],
      ),
    );
  }

  Widget _buildShooting(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = l10n.captureShooting(
      math.min(controller.shotsTaken + 1, controller.burst),
      controller.burst,
    );
    return Align(
      alignment: const Alignment(0, -0.3),
      child: Semantics(
        liveRegion: true,
        child: StickerCard(
          key: CaptureControlKeys.shooting,
          angle: -2,
          edgeWidth: PoseGoSticker.edgeSmall,
          borderRadius: PoseGoRadius.stickerSmall,
          elevation: StickerElevation.low,
          padding: const EdgeInsets.symmetric(
            horizontal: PoseGoSpace.lg,
            vertical: PoseGoSpace.md,
          ),
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
      ),
    );
  }
}
