import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';

import '../pose/camera_frame_source.dart';

import 'camera_focus.dart';
import 'camera_lens.dart';
import 'camera_permission.dart';
import 'camera_service.dart';

/// 相機打不開（裝置沒有相機、被其他 App 佔用、平台錯誤）。
class CameraUnavailableException implements Exception {
  const CameraUnavailableException(this.message);

  final String message;

  @override
  String toString() => 'CameraUnavailableException: $message';
}

/// 一顆已選定鏡頭的相機裝置，是 [PluginCameraService] 與 camera 套件之間的接縫。
///
/// 正式版是 [PluginCameraDevice]（包 `CameraController`）；單元測試以假的實作
/// 替換，在沒有相機的環境也能驗證 adapter 的流程。
abstract class CameraDevice {
  /// 開啟相機並開始預覽。失敗時丟出 [CameraUnavailableException]。
  Future<void> initialize();

  /// 拍一張照片，回傳 App 暫存目錄裡的檔案路徑。
  Future<String> takePicture();

  /// 取景預覽，填滿父層（cover）。
  Widget buildPreview();

  /// 釋放相機。
  Future<void> dispose();
}

/// 可提供 image stream 給姿勢辨識的 [CameraDevice]。
///
/// 獨立於 [CameraDevice] 之外：不支援的實作（例如測試用的假相機）不必實作，
/// [PluginCameraService] 會略過串流，預覽與拍照照常。
abstract interface class ImageStreamCameraDevice {
  /// 開始把畫面送給 [onFrame]。
  Future<void> startImageStream(void Function(CameraFrame frame) onFrame);

  /// 停止送畫面。
  Future<void> stopImageStream();
}

/// 以 pub.dev 官方 `camera` 套件實作的 [CameraService]。
///
/// - 開相機前先向 [CameraPermissionGateway] 查詢（不跳系統對話框），未允許就丟
///   [StateError]，請求權限由權限說明頁負責。
/// - 不錄音（`enableAudio: false`），影格只在預覽與拍照時使用，不會送出裝置。
/// - [initialize]、[dispose]、[capture]、[switchLens] 依呼叫順序排隊執行，
///   App 快速進出背景或切換頁面時不會同時開兩次相機或用到已釋放的相機。
///
/// 同時是姿勢辨識的 [CameraFrameSource]：[startFrameStream] 記住監聽者，
/// 相機每次開啟（回前景、換鏡頭）都自動接回 image stream。
class PluginCameraService
    implements
        CameraService,
        LensSwitchable,
        CameraFrameSource,
        FocusExposureCapable {
  PluginCameraService({
    required this._permission,
    Future<List<CameraDescription>> Function()? listCameras,
    CameraDevice Function(CameraDescription description)? createDevice,
    DateTime Function()? now,
    this.tick = const Duration(seconds: 1),
    CameraLens initialLens = CameraLens.back,
  }) : _listCameras = listCameras ?? availableCameras,
       _createDevice = createDevice ?? PluginCameraDevice.new,
       _now = now ?? DateTime.now,
       _lens = initialLens {
    _active.addListener(_attachFrameStream);
  }

  final CameraPermissionGateway _permission;
  final Future<List<CameraDescription>> Function() _listCameras;
  final CameraDevice Function(CameraDescription) _createDevice;
  final DateTime Function() _now;

  /// 倒數每一格的間隔。
  final Duration tick;

  final ValueNotifier<CameraDevice?> _active = ValueNotifier(null);
  List<CameraDescription>? _cameras;
  CameraLens _lens;
  Future<void> _tail = Future<void>.value();
  int _counter = 0;
  void Function(CameraFrame frame)? _frameListener;
  void Function(Object error)? _frameError;

  /// 依序執行，前一個失敗不影響下一個。
  Future<T> _serial<T>(Future<T> Function() op) {
    final result = _tail.then((_) => op());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  bool get isInitialized => _active.value != null;

  @override
  CameraLens get lens => _lens;

  @override
  bool get canSwitchLens {
    final cameras = _cameras;
    if (cameras == null) return false;
    return CameraLens.values.every(
      (lens) => cameras.any((c) => _lensOf(c) == lens),
    );
  }

  @override
  Future<CameraPermissionStatus> permissionStatus() => _permission.status();

  @override
  Future<void> initialize() => _serial(_open);

  @override
  Future<void> dispose() => _serial(_close);

  @override
  Future<void> switchLens() => _serial(() async {
    final target = _lens == CameraLens.back
        ? CameraLens.front
        : CameraLens.back;
    if (!canSwitchLens) return;
    _lens = target;
    if (_active.value != null) {
      await _close();
      await _open();
    }
  });

  @override
  Widget buildPreview(BuildContext context) =>
      ValueListenableBuilder<CameraDevice?>(
        valueListenable: _active,
        builder: (context, device, _) =>
            device?.buildPreview() ?? const _BlackPreview(),
      );

  @override
  Stream<int> startCountdown(Duration duration) =>
      countdownTicks(duration, tick: tick);

  // ---- 手點對焦與亮度（#86）：轉給目前開著的裝置；不支援或沒開就略過。

  FocusExposureCameraDevice? get _focusDevice {
    final device = _active.value;
    if (device is! FocusExposureCameraDevice) return null;
    final FocusExposureCameraDevice capable =
        device as FocusExposureCameraDevice;
    return capable;
  }

  @override
  bool get canFocus => _focusDevice != null;

  @override
  double? get previewAspectRatio => _focusDevice?.previewAspectRatio;

  @override
  Future<void> focusAt(Offset point) async => _focusDevice?.focusAt(point);

  @override
  Future<ExposureRange> exposureRange() async =>
      await _focusDevice?.exposureRange() ?? const ExposureRange(0, 0);

  @override
  Future<void> setExposureOffset(double ev) async =>
      _focusDevice?.setExposureOffset(ev);

  @override
  Future<void> resetFocusExposure() async => _focusDevice?.resetFocusExposure();

  @override
  Future<List<CapturedPhoto>> capture({int burstCount = 1}) {
    if (burstCount < 1) {
      throw ArgumentError.value(burstCount, 'burstCount', '至少要 1 張');
    }
    return _serial(() async {
      final device = _active.value;
      if (device == null) throw StateError('相機尚未開啟');
      final photos = <CapturedPhoto>[];
      for (var i = 0; i < burstCount; i++) {
        final path = await device.takePicture();
        final at = _now().toUtc();
        photos.add(
          CapturedPhoto(
            id: 'photo-${at.microsecondsSinceEpoch}-${_counter++}',
            capturedAt: at,
            filePath: path,
          ),
        );
      }
      return photos;
    });
  }

  @override
  Future<void> startFrameStream(
    void Function(CameraFrame frame) onFrame, {
    void Function(Object error)? onError,
  }) => _serial(() async {
    _frameListener = onFrame;
    _frameError = onError;
    _attachFrameStream();
  });

  @override
  Future<void> stopFrameStream() => _serial(() async {
    _frameListener = null;
    _frameError = null;
    final device = _active.value;
    if (device is ImageStreamCameraDevice) {
      try {
        await (device as ImageStreamCameraDevice).stopImageStream();
      } catch (_) {
        // 串流已停或相機已釋放，不影響預覽與拍照。
      }
    }
  });

  /// 相機開著且有人要畫面時，把 image stream 接到目前的相機。
  void _attachFrameStream() {
    final device = _active.value;
    final listener = _frameListener;
    if (device == null || listener == null) return;
    if (device is! ImageStreamCameraDevice) {
      _frameError?.call(UnsupportedError('這個相機不提供 image stream'));
      return;
    }
    final onError = _frameError;
    unawaited(
      (device as ImageStreamCameraDevice)
          .startImageStream((frame) {
            // 已停止或相機已換掉時不再送出。
            if (identical(_frameListener, listener) &&
                identical(_active.value, device)) {
              listener(frame);
            }
          })
          .catchError((Object error) {
            if (identical(_frameListener, listener)) onError?.call(error);
          }),
    );
  }

  Future<void> _open() async {
    if (_active.value != null) return;
    final status = await _permission.status();
    if (status != CameraPermissionStatus.granted) {
      throw StateError('相機權限未允許：${status.name}');
    }
    final cameras = _cameras ??= await _listCameras();
    if (cameras.isEmpty) {
      throw const CameraUnavailableException('這台裝置沒有可用的相機');
    }
    final description = cameras.firstWhere(
      (c) => _lensOf(c) == _lens,
      orElse: () => cameras.first,
    );
    _lens = _lensOf(description) ?? _lens;
    final device = _createDevice(description);
    try {
      await device.initialize();
    } catch (_) {
      await _disposeQuietly(device);
      rethrow;
    }
    _active.value = device;
  }

  Future<void> _close() async {
    final device = _active.value;
    if (device == null) return;
    // 先讓預覽換成黑畫面，再釋放相機，避免畫面引用已釋放的 controller。
    _active.value = null;
    await _disposeQuietly(device);
  }

  static Future<void> _disposeQuietly(CameraDevice device) async {
    try {
      await device.dispose();
    } catch (_) {
      // 釋放失敗不影響下一次開啟；平台端會在 App 結束時回收。
    }
  }

  static CameraLens? _lensOf(CameraDescription description) =>
      switch (description.lensDirection) {
        CameraLensDirection.back => CameraLens.back,
        CameraLensDirection.front => CameraLens.front,
        CameraLensDirection.external => null,
      };
}

/// 以 `CameraController` 實作的 [CameraDevice]。
class PluginCameraDevice
    implements
        CameraDevice,
        ImageStreamCameraDevice,
        FocusExposureCameraDevice {
  PluginCameraDevice(CameraDescription description)
    : _description = description,
      _controller = CameraController(
        description,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        // MediaPipe adapter 支援的格式：Android YUV_420_888、iOS BGRA8888。
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );

  final CameraDescription _description;
  final CameraController _controller;

  @override
  Future<void> startImageStream(void Function(CameraFrame frame) onFrame) {
    if (_controller.value.isStreamingImages) return Future<void>.value();
    final isFront = _description.lensDirection == CameraLensDirection.front;
    return _controller.startImageStream(
      (image) => onFrame(
        CameraFrame(
          image: image,
          sensorOrientation: _description.sensorOrientation,
          isFrontCamera: isFront,
          deviceOrientation: _controller.value.deviceOrientation,
        ),
      ),
    );
  }

  @override
  Future<void> stopImageStream() async {
    if (_controller.value.isStreamingImages) {
      await _controller.stopImageStream();
    }
  }

  @override
  Future<void> initialize() async {
    try {
      await _controller.initialize();
    } on CameraException catch (e) {
      throw CameraUnavailableException(e.description ?? e.code);
    }
  }

  @override
  Future<String> takePicture() async {
    try {
      return (await _controller.takePicture()).path;
    } on CameraException catch (e) {
      throw CameraUnavailableException(e.description ?? e.code);
    }
  }

  @override
  Widget buildPreview() => _CoverPreview(controller: _controller);

  @override
  Future<void> dispose() => _controller.dispose();

  // ---- 手點對焦與亮度（#86）。camera 套件的點座標是 0～1，原點在預覽左上；
  // 前鏡頭預覽是鏡像的，套件自己處理，這裡不翻轉（待實機驗證，見 #86）。

  @override
  double? get previewAspectRatio {
    final size = _controller.value.previewSize;
    if (size == null) return null;
    // previewSize 是感光元件方向（橫式），直式畫面寬／高要對調。
    return size.height / size.width;
  }

  @override
  Future<void> focusAt(Offset point) async {
    try {
      await _controller.setFocusPoint(point);
      await _controller.setExposurePoint(point);
    } on CameraException {
      // 裝置不支援手動對焦：維持自動，不中斷拍攝。
    }
  }

  @override
  Future<ExposureRange> exposureRange() async {
    try {
      return ExposureRange(
        await _controller.getMinExposureOffset(),
        await _controller.getMaxExposureOffset(),
      );
    } on CameraException {
      return const ExposureRange(0, 0);
    }
  }

  @override
  Future<void> setExposureOffset(double ev) async {
    try {
      await _controller.setExposureOffset(ev);
    } on CameraException {
      // 不支援曝光補償：略過。
    }
  }

  @override
  Future<void> resetFocusExposure() async {
    try {
      await _controller.setFocusPoint(null);
      await _controller.setExposurePoint(null);
      await _controller.setExposureOffset(0);
    } on CameraException {
      // 略過。
    }
  }
}

/// 把相機預覽等比放大到填滿父層（直式構圖）。
class _CoverPreview extends StatelessWidget {
  const _CoverPreview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CameraValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final size = value.previewSize;
        if (!value.isInitialized || size == null) return const _BlackPreview();
        // previewSize 是感光元件方向（橫式），直式畫面要對調寬高。
        return ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: size.height,
              height: size.width,
              child: CameraPreview(controller),
            ),
          ),
        );
      },
    );
  }
}

class _BlackPreview extends StatelessWidget {
  const _BlackPreview();

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0xFF000000), child: SizedBox.expand());
}
