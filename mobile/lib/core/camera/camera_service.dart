import 'dart:async';

import 'package:flutter/widgets.dart';

import 'camera_permission.dart';

/// 一次拍攝得到的照片。照片只存在手機上，上傳必須由使用者主動發起。
@immutable
class CapturedPhoto {
  const CapturedPhoto({
    required this.id,
    required this.capturedAt,
    this.filePath,
  });

  /// 本機唯一識別碼。
  final String id;

  /// 拍攝時間（UTC）。
  final DateTime capturedAt;

  /// 本機檔案路徑；stub 沒有實際檔案，為 null。
  final String? filePath;
}

/// 相機服務的抽象介面。
///
/// App shell 只依賴這個介面，實際的相機套件或平台通道在後續 issue 以
/// adapter 實作，不影響畫面程式碼。實作必須遵守：
/// - 相機畫面只在手機上處理，不得上傳。
/// - 手動快門與取消倒數永遠可用，不依賴 AI 是否正常。
abstract class CameraService {
  /// 是否已完成 [initialize]。
  bool get isInitialized;

  /// 目前相機權限狀態，不會跳出系統對話框。
  Future<CameraPermissionStatus> permissionStatus();

  /// 開啟相機並準備預覽。權限未允許時應丟出 [StateError]。
  Future<void> initialize();

  /// 取景預覽畫面。
  Widget buildPreview(BuildContext context);

  /// 開始倒數，依序發出剩餘秒數（例如 3、2、1、0），0 代表要拍照。
  ///
  /// 取消倒數的方式是取消這個 stream 的訂閱，實作必須立即停止。
  Stream<int> startCountdown(Duration duration);

  /// 拍照；[burstCount] 大於 1 時為連拍。
  Future<List<CapturedPhoto>> capture({int burstCount = 1});

  /// 釋放相機資源。
  Future<void> dispose();
}

/// 依序發出剩餘秒數到 0，每格間隔 [tick]。
///
/// 取消訂閱後 async* generator 會在下一個 yield 停止，不會再發出值。
Stream<int> countdownTicks(
  Duration duration, {
  Duration tick = const Duration(seconds: 1),
}) async* {
  for (var remaining = duration.inSeconds; remaining > 0; remaining--) {
    yield remaining;
    await Future<void>.delayed(tick);
  }
  yield 0;
}

/// 不接任何相機套件的 stub，供 app shell 與測試使用。
class StubCameraService implements CameraService {
  StubCameraService({
    this.permission = CameraPermissionStatus.unknown,
    this.tick = const Duration(seconds: 1),
    this.previewBuilder,
  });

  /// [permissionStatus] 回傳的固定值。
  CameraPermissionStatus permission;

  /// 倒數每一格的間隔；測試可縮短。
  final Duration tick;

  /// 預覽區的 placeholder；未提供時為黑色畫面。
  final WidgetBuilder? previewBuilder;

  bool _initialized = false;
  int _counter = 0;

  @override
  bool get isInitialized => _initialized;

  @override
  Future<CameraPermissionStatus> permissionStatus() async => permission;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  Widget buildPreview(BuildContext context) =>
      previewBuilder?.call(context) ??
      const ColoredBox(color: Color(0xFF000000), child: SizedBox.expand());

  @override
  Stream<int> startCountdown(Duration duration) =>
      countdownTicks(duration, tick: tick);

  @override
  Future<List<CapturedPhoto>> capture({int burstCount = 1}) async {
    if (burstCount < 1) {
      throw ArgumentError.value(burstCount, 'burstCount', '至少要 1 張');
    }
    final now = DateTime.now().toUtc();
    return List<CapturedPhoto>.generate(
      burstCount,
      (_) => CapturedPhoto(id: 'stub-${_counter++}', capturedAt: now),
    );
  }

  @override
  Future<void> dispose() async {
    _initialized = false;
  }
}
