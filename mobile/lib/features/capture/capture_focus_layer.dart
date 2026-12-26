import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/posego_palette.dart';
import '../../app/theme/posego_tokens.dart';
import '../../core/camera/camera_focus.dart';
import '../../core/camera/camera_service.dart';
import '../../l10n/app_localizations.dart';

/// 對焦層元件的 key，測試用。
abstract final class CaptureFocusKeys {
  static const layer = Key('capture.focus.layer');
  static const box = Key('capture.focus.box');
  static const exposure = Key('capture.focus.exposure');
}

/// 手點對焦與亮度（#86）：蓋在預覽上的手勢層。
///
/// 點一下：以該點對焦與測光，畫黃色對焦框，右側出現亮度滑桿（EV）；拖曳滑桿調亮度。
/// 對焦框 1.5 秒後淡出，滑桿在最後一次操作 2.5 秒後隱藏。再點別處重新對焦。
/// 相機不支援（stub、裝置沒開）時什麼都不顯示，點擊也不做事。
/// [resetToken] 變動（換鏡頭、重開相機）時回到自動對焦與 EV 0。
class CaptureFocusLayer extends StatefulWidget {
  const CaptureFocusLayer({
    super.key,
    required this.camera,
    required this.cameraReady,
    this.resetToken = 0,
  });

  final CameraService camera;
  final bool cameraReady;
  final int resetToken;

  static const boxSize = 76.0;
  static const boxDuration = Duration(milliseconds: 1500);
  static const sliderDuration = Duration(milliseconds: 2500);

  @override
  State<CaptureFocusLayer> createState() => _CaptureFocusLayerState();
}

class _CaptureFocusLayerState extends State<CaptureFocusLayer> {
  Offset? _point;
  bool _boxVisible = false;
  bool _sliderVisible = false;
  ExposureRange _range = const ExposureRange(0, 0);
  double _ev = 0;
  Timer? _boxTimer;
  Timer? _sliderTimer;

  FocusExposureCapable? get _focus {
    final camera = widget.camera;
    if (camera is! FocusExposureCapable) return null;
    final FocusExposureCapable capable = camera as FocusExposureCapable;
    return capable.canFocus ? capable : null;
  }

  @override
  void didUpdateWidget(CaptureFocusLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetToken != widget.resetToken ||
        (oldWidget.cameraReady && !widget.cameraReady)) {
      _reset();
    }
  }

  void _reset() {
    _boxTimer?.cancel();
    _sliderTimer?.cancel();
    _ev = 0;
    _point = null;
    _boxVisible = false;
    _sliderVisible = false;
    unawaited(_focus?.resetFocusExposure());
    if (mounted) setState(() {});
  }

  Future<void> _onTapDown(TapDownDetails details, Size size) async {
    final focus = _focus;
    if (focus == null || !widget.cameraReady) return;
    final local = details.localPosition;
    unawaited(
      focus.focusAt(canvasToImagePoint(local, size, focus.previewAspectRatio)),
    );
    final range = await focus.exposureRange();
    if (!mounted) return;
    setState(() {
      _point = local;
      _range = range;
      _boxVisible = true;
      _sliderVisible = !range.isFixed;
    });
    _armTimers();
  }

  void _armTimers() {
    _boxTimer?.cancel();
    _sliderTimer?.cancel();
    _boxTimer = Timer(CaptureFocusLayer.boxDuration, () {
      if (mounted) setState(() => _boxVisible = false);
    });
    _sliderTimer = Timer(CaptureFocusLayer.sliderDuration, () {
      if (mounted) setState(() => _sliderVisible = false);
    });
  }

  void _onExposureChanged(double value) {
    setState(() {
      _ev = value;
      _boxVisible = true;
    });
    unawaited(_focus?.setExposureOffset(value));
    _armTimers();
  }

  @override
  void dispose() {
    _boxTimer?.cancel();
    _sliderTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final point = _point;
        // 對焦框與滑桿靠邊時往內收，不要超出畫面。
        const box = CaptureFocusLayer.boxSize;
        const sliderWidth = 44.0, sliderHeight = 180.0;
        final left = point == null
            ? 0.0
            : (point.dx - box / 2).clamp(
                0.0,
                size.width - box - sliderWidth - 8,
              );
        final top = point == null
            ? 0.0
            : (point.dy - box / 2).clamp(0.0, size.height - box);
        final sliderTop = point == null
            ? 0.0
            : (point.dy - sliderHeight / 2).clamp(
                0.0,
                size.height - sliderHeight,
              );
        return Stack(
          key: CaptureFocusKeys.layer,
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapDown: (d) => unawaited(_onTapDown(d, size)),
            ),
            if (point != null)
              Positioned(
                left: left,
                top: top,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _boxVisible ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Semantics(
                      label: l10n.captureFocusSemantics,
                      child: Container(
                        key: CaptureFocusKeys.box,
                        width: box,
                        height: box,
                        decoration: BoxDecoration(
                          border: Border.all(color: p.stickerYellow, width: 2),
                          borderRadius: BorderRadius.circular(
                            PoseGoRadius.chip,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: p.ink.withValues(alpha: 0.4),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (point != null && _sliderVisible)
              Positioned(
                left: left + box + 8,
                top: sliderTop,
                width: sliderWidth,
                height: sliderHeight,
                child: Column(
                  children: [
                    Icon(
                      Icons.wb_sunny_rounded,
                      size: 18,
                      color: p.stickerYellow,
                    ),
                    Expanded(
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Semantics(
                          label: l10n.captureExposureSemantics,
                          child: Slider(
                            key: CaptureFocusKeys.exposure,
                            min: _range.min,
                            max: _range.max,
                            value: _ev.clamp(_range.min, _range.max),
                            activeColor: p.stickerYellow,
                            inactiveColor: p.stickerEdge.withValues(alpha: 0.6),
                            onChanged: _onExposureChanged,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
