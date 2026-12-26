import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/screen_keys.dart';
import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../app/theme/posego_typography.dart';
import '../../core/camera/camera_lens.dart';
import '../../core/camera/camera_permission.dart';
import '../../core/camera/camera_service.dart';
import '../../core/di/app_services.dart';
import '../../core/sync/capture_session_record.dart';
import '../../core/sync/capture_session_recorder.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';
import '../../shared/poses/pose_copy.dart';
import '../../shared/poses/pose_source.dart';
import '../../shared/widgets/sticker_card.dart';
import 'capture_controls.dart';
import 'capture_overlays.dart';
import 'live_pose_overlay.dart';
import 'shutter_controller.dart';

/// 拍攝畫面元件的 key，測試用。
abstract final class CaptureSessionKeys {
  static const close = Key('capture.close');
  static const poseLabel = Key('capture.poseLabel');
  static const countdown = Key('capture.countdown');
  static const coachAdjust = Key('capture.coach.adjust');
  static const coachAchieved = Key('capture.coach.achieved');
  static const timer = CaptureControlKeys.timer;
  static const flip = CaptureControlKeys.flip;
  static const shutter = CaptureControlKeys.shutter;
  static const autoCountdown = CaptureControlKeys.autoCountdown;
  static const skeleton = Key('capture.skeleton');
  static const cameraError = Key('capture.cameraError');
  static const cameraRetry = Key('capture.cameraRetry');
}

/// 腳架拍攝畫面。
///
/// 全幅預覽（[AppServices.camera] 的 `buildPreview`）、三分格線、
/// 白色骨架導引、右上黃色倒數貼紙、左下紅／綠修正提示、底部白色控制列。
/// 倒數與修正提示仍是假狀態：倒數顯示目前選的秒數，提示固定一紅一綠。
/// 即時骨架與「即時教練暫停」提示由 [LivePoseOverlay] 負責。
/// 手動快門永遠在控制列中央，不依賴 AI。
///
/// 相機生命週期：進入畫面先查詢權限（不跳系統對話框），未允許就換成權限說明頁；
/// 允許才開啟相機。App 進背景（inactive／hidden／paused）時釋放相機，回前景重新
/// 開啟；離開畫面時釋放相機。
class CaptureSessionScreen extends StatefulWidget {
  const CaptureSessionScreen({super.key, this.poseId});

  /// 要對齊的姿勢；未提供時用預設示範姿勢。
  final String? poseId;

  /// 計時器可選的秒數（產品規格：3／5／10 秒）。
  static const timerOptions = ShutterController.secondsOptions;

  @override
  State<CaptureSessionScreen> createState() => _CaptureSessionScreenState();
}

enum _CameraPhase { checking, ready, error }

class _CaptureSessionScreenState extends State<CaptureSessionScreen>
    with WidgetsBindingObserver {
  bool _autoCountdown = true;
  _CameraPhase _phase = _CameraPhase.checking;
  bool _suspended = false;
  late CameraService _camera;
  late CameraPermissionGateway _permission;
  ShutterController? _shutterController;

  // 這次拍攝的 metadata（離開畫面時上傳，見 [dispose]）。
  // 張數只算實際存檔的照片（stub 相機沒有檔案，不算）。
  final _startedAt = DateTime.now();
  int _photoCount = 0;
  bool _usedCountdown = false;
  CaptureSessionRecorder? _recorder;
  Pose? _pose; // 最近一次畫出來的姿勢（dispose 時不能再讀 context）

  /// 倒數、連拍與手動快門的狀態；服務就緒後才建立。
  ShutterController get _shutter => _shutterController!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppServicesScope.of(context);
    _camera = services.camera;
    _permission = services.cameraPermission;
    _recorder = services.captureSessions;
    _shutterController ??= ShutterController(
      camera: _camera,
      store: services.photoStore,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shutter.dispose();
    unawaited(_camera.dispose());
    _recordSession();
    super.dispose();
  }

  /// 拍了至少一張才算一次拍攝。記錄失敗（或未登入）不影響離開畫面。
  void _recordSession() {
    final recorder = _recorder;
    if (_photoCount == 0 || recorder == null) return;
    final pose = _pose;
    if (pose == null) return;
    unawaited(
      recorder
          .record(
            CaptureSessionRecord(
              clientSessionId: CaptureSessionRecord.newClientSessionId(),
              poseSlug: pose.slug,
              sceneSlug: pose.scene.slug,
              startedAt: _startedAt,
              endedAt: DateTime.now(),
              photoCount: _photoCount,
              usedCountdown: _usedCountdown,
            ),
          )
          .catchError((Object e) => debugPrint('記錄拍攝 session 失敗：$e')),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (!_suspended) {
          _suspended = true;
          // 進背景時取消倒數，回來不會在使用者不知情下突然拍照。
          _shutter.cancel();
          unawaited(_camera.dispose());
        }
      case AppLifecycleState.resumed:
        if (_suspended) {
          _suspended = false;
          unawaited(_start());
        }
      case AppLifecycleState.detached:
        break;
    }
  }

  /// 查詢權限，允許才開啟相機；未允許就換成權限說明頁。
  Future<void> _start() async {
    if (!mounted) return;
    setState(() => _phase = _CameraPhase.checking);
    final CameraPermissionStatus status;
    try {
      // 與 onboarding、權限說明頁看同一個 gateway，只查詢不跳對話框。
      status = await _permission.status();
    } catch (_) {
      if (mounted) setState(() => _phase = _CameraPhase.error);
      return;
    }
    if (!mounted || _suspended) return;
    if (status != CameraPermissionStatus.granted) {
      context.pushReplacement(
        Routes.capturePermissionFor(
          blocked:
              status == CameraPermissionStatus.permanentlyDenied ||
              status == CameraPermissionStatus.restricted,
          poseId: widget.poseId,
        ),
      );
      return;
    }
    try {
      await _camera.initialize();
      if (!mounted) return;
      setState(() => _phase = _CameraPhase.ready);
    } catch (_) {
      if (!mounted || _suspended) return;
      setState(() => _phase = _CameraPhase.error);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 手動快門：任何狀態都可以按，相機沒開時給提示而不是停用按鈕。
  Future<void> _onShutter() => _handle(_shutter.shutterNow());

  /// 開始倒數，倒數到 0 才拍；倒數中可以取消。
  Future<void> _onStartCountdown() async =>
      _afterOutcome(await _shutter.startCountdown(), viaCountdown: true);

  /// 取消倒數：取消後不會拍照。
  void _onCancelCountdown() {
    _shutter.cancel();
    _showMessage(AppLocalizations.of(context).captureCountdownCancelled);
  }

  Future<void> _handle(Future<ShutterOutcome> pending) async =>
      _afterOutcome(await pending);

  Future<void> _afterOutcome(
    ShutterOutcome outcome, {
    bool viaCountdown = false,
  }) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    switch (outcome) {
      case ShutterCaptured(:final photos):
        final saved = photos.where((photo) => photo.filePath != null).length;
        _photoCount += saved;
        if (saved > 0 && viaCountdown) _usedCountdown = true;
        // stub 沒有實際檔案：維持示意提示。
        if (photos.every((photo) => photo.filePath == null)) {
          _showMessage(l10n.captureDemoNotice);
        } else {
          await context.push(Routes.captureReview, extra: photos);
        }
      case ShutterNotReady():
        _showMessage(l10n.captureCameraNotReady);
      case ShutterFailed():
        _showMessage(l10n.captureFailed);
      case ShutterCancelled():
      case ShutterIgnored():
        break;
    }
  }

  Future<void> _onFlip() async {
    final l10n = AppLocalizations.of(context);
    // 換鏡頭是 LensSwitchable 的能力，不在 CameraService 介面裡；stub 不支援。
    final camera = _camera;
    if (camera is! LensSwitchable) {
      _showMessage(l10n.captureDemoNotice);
      return;
    }
    final LensSwitchable switchable = camera as LensSwitchable;
    if (!switchable.canSwitchLens) {
      _showMessage(l10n.captureSingleLens);
      return;
    }
    try {
      await switchable.switchLens();
      if (mounted) setState(() => _phase = _CameraPhase.ready);
    } catch (_) {
      if (mounted) setState(() => _phase = _CameraPhase.error);
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final pose = PoseSourceScope.of(context).byIdOrDefault(widget.poseId);
    _pose = pose;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        key: ScreenKeys.captureSession,
        backgroundColor: p.ink,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            // 骨架：寬約畫面 54%，頂端在畫面高度 30% 處（草稿 B）。
            final skeletonWidth = math.min(size.width * 0.54, 260.0);
            return Stack(
              fit: StackFit.expand,
              children: [
                _camera.buildPreview(context),
                IgnorePointer(
                  child: CustomPaint(
                    painter: RuleOfThirdsPainter(
                      color: p.stickerEdge.withValues(alpha: 0.3),
                    ),
                  ),
                ),
                Positioned(
                  top: size.height * 0.3,
                  left: (size.width - skeletonWidth) / 2,
                  width: skeletonWidth,
                  child: IgnorePointer(
                    child: AspectRatio(
                      aspectRatio:
                          PoseSkeletonPainter.designSize.width /
                          PoseSkeletonPainter.designSize.height,
                      child: CustomPaint(
                        key: CaptureSessionKeys.skeleton,
                        painter: PoseSkeletonPainter(
                          color: p.stickerEdge.withValues(alpha: 0.85),
                          shadowColor: p.ink.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  ),
                ),
                LivePoseOverlay(cameraReady: _phase == _CameraPhase.ready),
                if (_phase == _CameraPhase.error) _CameraError(onRetry: _start),
                SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TopBar(
                        poseLabel: l10n.capturePoseTripodMode(
                          PoseCopy.forPose(l10n, pose).name,
                        ),
                        onClose: _close,
                      ),
                      const SizedBox(height: PoseGoSpace.md),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 22),
                          child: ListenableBuilder(
                            listenable: _shutter,
                            builder: (context, _) => _shutter.isCounting
                                ? const SizedBox.square(dimension: 120)
                                : _CountdownSticker(seconds: _shutter.seconds),
                          ),
                        ),
                      ),
                      const Spacer(),
                      const Padding(
                        padding: EdgeInsets.only(left: PoseGoSpace.gutter),
                        child: _CoachPrompts(),
                      ),
                      const SizedBox(height: PoseGoSpace.md),
                      CaptureControlBar(
                        controller: _shutter,
                        autoCountdown: _autoCountdown,
                        onAutoCountdownChanged: (v) =>
                            setState(() => _autoCountdown = v),
                        onShutter: _onShutter,
                        onStartCountdown: _onStartCountdown,
                        onFlip: _onFlip,
                      ),
                    ],
                  ),
                ),
                CountdownOverlay(
                  controller: _shutter,
                  onCancel: _onCancelCountdown,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 相機打不開時蓋在預覽上的說明與重試鈕；控制列（含快門）仍可操作。
class _CameraError extends StatelessWidget {
  const _CameraError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: PoseGoSpace.gutter),
        child: StickerCard(
          key: CaptureSessionKeys.cameraError,
          padding: const EdgeInsets.all(PoseGoSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.no_photography_outlined, size: 40, color: p.ink),
              const SizedBox(height: PoseGoSpace.sm),
              Text(
                l10n.captureCameraUnavailable,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: PoseGoSpace.md),
              FilledButton(
                key: CaptureSessionKeys.cameraRetry,
                onPressed: onRetry,
                child: Text(l10n.captureCameraRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.poseLabel, required this.onClose});

  final String poseLabel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PoseGoSpace.gutter,
        PoseGoSpace.sm,
        PoseGoSpace.gutter,
        0,
      ),
      child: Row(
        children: [
          IconButton(
            key: CaptureSessionKeys.close,
            tooltip: l10n.captureClose,
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: PoseGoSpace.md),
          Flexible(
            child: StickerCard(
              key: CaptureSessionKeys.poseLabel,
              angle: -2,
              edgeWidth: PoseGoSticker.edgeSmall,
              borderRadius: PoseGoRadius.stickerSmall,
              elevation: StickerElevation.low,
              padding: const EdgeInsets.symmetric(
                horizontal: PoseGoSpace.md,
                vertical: PoseGoSpace.sm,
              ),
              child: Text(
                poseLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 右上黃色圓形倒數貼紙。黃色＝「現在這一步」。
class _CountdownSticker extends StatelessWidget {
  const _CountdownSticker({required this.seconds});

  final int seconds;

  static const _size = 120.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return SizedBox.square(
      dimension: _size,
      child: StickerCard(
        key: CaptureSessionKeys.countdown,
        fill: p.currentStep,
        shape: BoxShape.circle,
        angle: 8,
        edgeWidth: PoseGoSticker.edgeCountdown,
        padding: EdgeInsets.zero,
        semanticLabel: l10n.captureCountdownSemantics(seconds),
        child: Center(
          child: Text(
            '$seconds',
            style: context.type.countdown.copyWith(
              fontSize: seconds >= 10 ? 60 : 72,
            ),
          ),
        ),
      ),
    );
  }
}

/// 左下修正提示：紅＝要調整，薄荷＝已達成。提示會停留到做到為止（目前為靜態示意）。
class _CoachPrompts extends StatelessWidget {
  const _CoachPrompts();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final style = Theme.of(context).textTheme.titleMedium;
    const padding = EdgeInsets.symmetric(
      horizontal: PoseGoSpace.md + 2,
      vertical: PoseGoSpace.sm + 2,
    );
    final adjust = l10n.captureCoachLowerLeftShoulder;
    final achieved = l10n.captureCoachFullBodyInFrame;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          StickerCard.tone(
            key: CaptureSessionKeys.coachAdjust,
            tone: StickerTone.red,
            palette: p,
            angle: -2,
            edgeWidth: PoseGoSticker.edgeSmall,
            borderRadius: PoseGoRadius.stickerSmall,
            elevation: StickerElevation.low,
            padding: padding,
            semanticLabel: l10n.captureCoachAdjustSemantics(adjust),
            child: Text(
              adjust,
              style: style?.copyWith(color: StickerTone.red.foreground(p)),
            ),
          ),
          const SizedBox(height: PoseGoSpace.md),
          StickerCard(
            key: CaptureSessionKeys.coachAchieved,
            fill: p.achieved,
            angle: 2,
            edgeWidth: PoseGoSticker.edgeSmall,
            borderRadius: PoseGoRadius.stickerSmall,
            elevation: StickerElevation.low,
            padding: padding,
            semanticLabel: l10n.captureCoachAchievedSemantics(achieved),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(achieved, style: style)),
                const SizedBox(width: PoseGoSpace.xs),
                const Icon(Icons.check_rounded, size: 22),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
