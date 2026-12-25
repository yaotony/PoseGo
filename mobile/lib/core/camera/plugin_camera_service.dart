import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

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

/// 以 pub.dev 官方 `camera` 套件實作的 [CameraService]。
///
/// - 開相機前先向 [CameraPermissionGateway] 查詢（不跳系統對話框），未允許就丟
///   [StateError]，請求權限由權限說明頁負責。
/// - 不錄音（`enableAudio: false`），影格只在預覽與拍照時使用，不會送出裝置。
/// - [initialize]、[dispose]、[capture]、[switchLens] 依呼叫順序排隊執行，
///   App 快速進出背景或切換頁面時不會同時開兩次相機或用到已釋放的相機。
class PluginCameraService implements CameraService, LensSwitchable {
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
       _lens = initialLens;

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
class PluginCameraDevice implements CameraDevice {
  PluginCameraDevice(CameraDescription description)
    : _controller = CameraController(
        description,
        ResolutionPreset.veryHigh,
        enableAudio: false,
      );

  final CameraController _controller;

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
