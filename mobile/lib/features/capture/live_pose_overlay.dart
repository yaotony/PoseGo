import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/di/app_services.dart';
import '../../core/pose/blazepose_topology.dart';
import '../../core/pose/pose_estimator.dart';
import '../../core/pose/pose_frame_geometry.dart';
import 'coach_prompt_controller.dart';
import 'coach_prompt_panel.dart';
import 'live_pose_coach_controller.dart';

/// 即時教練疊圖元件的 key，測試用。
abstract final class LivePoseOverlayKeys {
  static const skeleton = Key('capture.liveSkeleton');
  static const pausedHint = CoachPromptKeys.paused;
  static const offHint = CoachPromptKeys.off;
}

/// 拍攝畫面上的即時教練層：在預覽上畫出偵測到的骨架，並把每個畫面與狀態交給
/// [coach]（提示區，見 [CoachPromptPanel]）比對參考姿勢。
///
/// 沒有 [coach] 時，AI 失敗或太慢的「即時教練暫停」說明由這一層自己畫在左上；
/// 有 [coach] 時改由提示區顯示（同一個位置只顯示一條）。
///
/// 自己管理 [PoseEstimator] 的啟停（相機開好且 App 在前景才辨識），不攔截觸控，
/// 預覽與快門不依賴這一層。
class LivePoseOverlay extends StatefulWidget {
  const LivePoseOverlay({
    super.key,
    required this.cameraReady,
    this.coach,
    this.onFrame,
  });

  /// 相機是否已開啟並在預覽。
  final bool cameraReady;

  /// 提示區；收到每個畫面與即時教練狀態。
  final CoachPromptController? coach;

  /// 每次有新影格（或影格消失）時回呼，附影格長寬比；構圖輔助用鼻子位置判斷是否在交點上（#83）。
  final void Function(PoseFrame? frame, double? aspectRatio)? onFrame;

  @override
  State<LivePoseOverlay> createState() => _LivePoseOverlayState();
}

class _LivePoseOverlayState extends State<LivePoseOverlay>
    with WidgetsBindingObserver {
  LivePoseCoachController? _controller;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppServicesScope.of(context);
    final controller = _controller;
    if (controller != null &&
        identical(controller.estimator, services.poseEstimator)) {
      return;
    }
    controller?.dispose();
    _controller = LivePoseCoachController(
      estimator: services.poseEstimator,
      enabled: services.liveCoach.enabled,
    )..addListener(_forwardToCoach);
    _forwardToCoach();
    _controller!.setActive(_isActive);
  }

  @override
  void didUpdateWidget(LivePoseOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.coach, widget.coach)) _forwardToCoach();
    _controller?.setActive(_isActive);
  }

  /// 把最新的畫面與狀態交給提示區比對。
  void _forwardToCoach() {
    final controller = _controller;
    if (controller == null) return;
    final estimator = controller.estimator;
    widget.onFrame?.call(
      controller.frame,
      estimator is PoseFrameGeometry
          ? (estimator as PoseFrameGeometry).frameAspectRatio
          : null,
    );
    final coach = widget.coach;
    if (coach == null) return;
    coach.onLiveCoach(
      status: controller.status,
      frame: controller.frame,
      threshold: estimator.confidenceThreshold,
      aspectRatio: estimator is PoseFrameGeometry
          ? (estimator as PoseFrameGeometry).frameAspectRatio
          : null,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _controller?.setActive(_isActive);
  }

  bool get _isActive => widget.cameraReady && _foreground;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final estimator = controller.estimator;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final status = controller.status;
        final frame = controller.frame;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (frame != null)
              IgnorePointer(
                child: CustomPaint(
                  key: LivePoseOverlayKeys.skeleton,
                  painter: LivePoseSkeletonPainter(
                    frame: frame,
                    threshold: estimator.confidenceThreshold,
                    frameAspectRatio: estimator is PoseFrameGeometry
                        ? (estimator as PoseFrameGeometry).frameAspectRatio
                        : null,
                    color: context.palette.achieved,
                    outlineColor: context.palette.ink,
                  ),
                ),
              ),
            if (widget.coach == null &&
                (status.isPaused || status == LiveCoachStatus.off))
              _LiveCoachHint(status: status),
          ],
        );
      },
    );
  }
}

/// 沒有提示區時，左上（姿勢名牌下方）的即時教練狀態說明，不擋快門與倒數。
class _LiveCoachHint extends StatelessWidget {
  const _LiveCoachHint({required this.status});

  final LiveCoachStatus status;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          // 避開上方的關閉鈕與姿勢名牌、右側的倒數貼紙。
          padding: const EdgeInsets.fromLTRB(PoseGoSpace.gutter, 72, 150, 0),
          child: Semantics(
            liveRegion: true,
            child: LiveCoachStatusCard(status: status),
          ),
        ),
      ),
    );
  }
}

/// 把 [PoseFrame] 的 0–1 座標畫在以 cover 方式裁切的預覽上。
///
/// [frameAspectRatio] 是座標所依據的畫面寬／高；與畫布不同時依 `BoxFit.cover`
/// 的規則放大置中（與預覽一致），null 時視為與畫布同形狀。
class LivePoseSkeletonPainter extends CustomPainter {
  LivePoseSkeletonPainter({
    required this.frame,
    required this.threshold,
    required this.color,
    required this.outlineColor,
    this.frameAspectRatio,
  });

  final PoseFrame frame;
  final double threshold;
  final double? frameAspectRatio;
  final Color color;
  final Color outlineColor;

  /// 0–1 座標對應到畫布上的位置。
  static Offset project(double x, double y, Size size, double? aspectRatio) {
    if (aspectRatio == null || aspectRatio <= 0 || size.isEmpty) {
      return Offset(x * size.width, y * size.height);
    }
    final canvasRatio = size.width / size.height;
    final double width;
    final double height;
    if (canvasRatio > aspectRatio) {
      width = size.width;
      height = size.width / aspectRatio;
    } else {
      height = size.height;
      width = size.height * aspectRatio;
    }
    final dx = (size.width - width) / 2;
    final dy = (size.height - height) / 2;
    return Offset(dx + x * width, dy + y * height);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final points = <int, Offset>{
      for (final l in frame.landmarks)
        if (l.confidence >= threshold)
          l.index: project(l.x, l.y, size, frameAspectRatio),
    };
    if (points.isEmpty) return;
    final outline = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in BlazePose.connections) {
      final pa = points[a];
      final pb = points[b];
      if (pa == null || pb == null) continue;
      canvas.drawLine(pa, pb, outline);
      canvas.drawLine(pa, pb, line);
    }
    final dotOutline = Paint()..color = outlineColor;
    final dot = Paint()..color = color;
    for (final index in BlazePose.keyBodyLandmarks) {
      final point = points[index];
      if (point == null) continue;
      canvas.drawCircle(point, 6, dotOutline);
      canvas.drawCircle(point, 4, dot);
    }
  }

  @override
  bool shouldRepaint(LivePoseSkeletonPainter oldDelegate) =>
      !identical(oldDelegate.frame, frame) ||
      oldDelegate.threshold != threshold ||
      oldDelegate.frameAspectRatio != frameAspectRatio ||
      oldDelegate.color != color ||
      oldDelegate.outlineColor != outlineColor;
}
