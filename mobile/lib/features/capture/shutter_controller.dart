import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/camera/camera_service.dart';
import '../../core/capture/photo_metadata.dart';
import '../../core/capture/photo_store.dart';
import '../../core/consent/consent_store.dart';

/// 拍攝流程目前的階段。
enum ShutterPhase {
  /// 閒置，可以開始倒數或直接拍。
  idle,

  /// 倒數中，可隨時取消。
  counting,

  /// 拍照中（含連拍），不可取消。
  capturing,
}

/// 一次拍攝請求的結果。
sealed class ShutterOutcome {
  const ShutterOutcome();
}

/// 拍到了 [photos]（依拍攝順序，已搬進私有目錄）。
class ShutterCaptured extends ShutterOutcome {
  const ShutterCaptured(this.photos);

  final List<CapturedPhoto> photos;
}

/// 相機還沒開啟。
class ShutterNotReady extends ShutterOutcome {
  const ShutterNotReady();
}

/// 倒數被取消，沒有拍照。
class ShutterCancelled extends ShutterOutcome {
  const ShutterCancelled();
}

/// 拍照失敗，一張都沒拍到。
class ShutterFailed extends ShutterOutcome {
  const ShutterFailed();
}

/// 已經在倒數或拍照中，這次請求被忽略。
class ShutterIgnored extends ShutterOutcome {
  const ShutterIgnored();
}

/// 倒數、連拍與手動快門的狀態機，不含任何畫面。
///
/// - 倒數秒數 [seconds]（3／5／10）、連拍張數 [burst]（1／3／5）。
/// - [startCountdown]：倒數到 0 才拍；[cancel] 取消後保證不會拍照。
/// - [shutterNow]：手動快門，永遠可按；倒數中按下會取消倒數並立刻拍。
/// - 每張照片拍下的瞬間觸發觸覺回饋，拍完交給 [PhotoStore] 搬進私有目錄。
class ShutterController extends ChangeNotifier {
  ShutterController({
    required this._camera,
    required this._store,
    Future<void> Function()? haptic,
    PhotoMetadataWriter? metadata,
    LocationProvider? location,
    this._consent,
    int seconds = 5,
    int burst = 1,
  }) : _haptic = haptic ?? HapticFeedback.heavyImpact,
       _metadata = metadata ?? const NoopPhotoMetadataWriter(),
       _location = location ?? const NoopLocationProvider(),
       _seconds = secondsOptions.contains(seconds) ? seconds : 5,
       _burst = burstOptions.contains(burst) ? burst : 1;

  /// 照片資訊（#87）：存檔後寫 EXIF；有同意「照片寫入位置」才取 GPS。
  final PhotoMetadataWriter _metadata;
  final LocationProvider _location;
  final ConsentStore? _consent;

  /// 拍照前取位置：沒同意就不取；取不到或逾時回傳 null。
  Future<PhotoLocation?> _locationIfConsented() async {
    final consent = _consent;
    if (consent == null || !consent.isGranted(ConsentPurpose.photoLocation)) {
      return null;
    }
    return _location.current(timeout: const Duration(seconds: 2));
  }

  /// 寫入每張已存檔照片的 EXIF；寫入失敗不影響結果。
  Future<void> _writeMetadata(
    List<CapturedPhoto> photos,
    PhotoLocation? location,
  ) async {
    for (final photo in photos) {
      final path = photo.filePath;
      if (path == null) continue;
      try {
        await _metadata.write(
          path,
          PhotoMetadata(capturedAt: photo.capturedAt, location: location),
        );
      } catch (_) {
        // EXIF 寫不進去（檔案格式、權限）就算了，照片已經存好。
      }
    }
  }

  /// 可選的倒數秒數：0 = 關（按快門直接拍），其餘 3／5／10 秒（#85）。
  static const secondsOptions = [0, 3, 5, 10];

  /// 可選的連拍張數。
  static const burstOptions = [1, 3, 5];

  final CameraService _camera;
  final PhotoStore _store;
  final Future<void> Function() _haptic;

  int _seconds;
  int _burst;
  ShutterPhase _phase = ShutterPhase.idle;
  int _remaining = 0;
  int _shotsTaken = 0;
  bool _disposed = false;
  StreamSubscription<int>? _subscription;
  Completer<bool>? _countdownDone;

  int get seconds => _seconds;
  int get burst => _burst;
  ShutterPhase get phase => _phase;

  /// 倒數中的剩餘秒數；只在 [ShutterPhase.counting] 有意義。
  int get remaining => _remaining;

  /// 這次連拍已拍下幾張；只在 [ShutterPhase.capturing] 有意義。
  int get shotsTaken => _shotsTaken;

  bool get isCounting => _phase == ShutterPhase.counting;
  bool get isCapturing => _phase == ShutterPhase.capturing;

  set seconds(int value) {
    if (_phase != ShutterPhase.idle || value == _seconds) return;
    assert(secondsOptions.contains(value), '不支援的倒數秒數：$value');
    _seconds = value;
    notifyListeners();
  }

  set burst(int value) {
    if (_phase != ShutterPhase.idle || value == _burst) return;
    assert(burstOptions.contains(value), '不支援的連拍張數：$value');
    _burst = value;
    notifyListeners();
  }

  void _setPhase(ShutterPhase phase) {
    _phase = phase;
    if (!_disposed) notifyListeners();
  }

  /// 開始倒數，倒數到 0 時拍 [burst] 張。倒數被取消時回傳 [ShutterCancelled]。
  Future<ShutterOutcome> startCountdown() async {
    if (_phase != ShutterPhase.idle) return const ShutterIgnored();
    if (!_camera.isInitialized) return const ShutterNotReady();

    final done = Completer<bool>();
    _countdownDone = done;
    _remaining = _seconds;
    _setPhase(ShutterPhase.counting);
    _subscription = _camera
        .startCountdown(Duration(seconds: _seconds))
        .listen(
          (value) {
            _remaining = value;
            if (!_disposed) notifyListeners();
            if (value == 0 && !done.isCompleted) done.complete(true);
          },
          onError: (Object _) {
            if (!done.isCompleted) done.complete(false);
          },
          onDone: () {
            if (!done.isCompleted) done.complete(false);
          },
        );

    final reachedZero = await done.future;
    await _subscription?.cancel();
    _subscription = null;
    _countdownDone = null;
    if (!reachedZero || _disposed) {
      // cancel() 已經把階段改回 idle；若同時有手動快門接手，不要覆蓋它的階段。
      if (_phase == ShutterPhase.counting) _setPhase(ShutterPhase.idle);
      return const ShutterCancelled();
    }
    return _capture();
  }

  /// 取消倒數。取消後不會拍照；不在倒數中時沒有作用。
  void cancel() {
    if (_phase != ShutterPhase.counting) return;
    final sub = _subscription;
    _subscription = null;
    unawaited(sub?.cancel());
    _setPhase(ShutterPhase.idle);
    final done = _countdownDone;
    if (done != null && !done.isCompleted) done.complete(false);
  }

  /// 手動快門：立刻拍 [burst] 張。倒數中按下會先取消倒數。
  Future<ShutterOutcome> shutterNow() async {
    if (_phase == ShutterPhase.capturing) return const ShutterIgnored();
    if (!_camera.isInitialized) return const ShutterNotReady();
    cancel();
    return _capture();
  }

  Future<ShutterOutcome> _capture() async {
    _shotsTaken = 0;
    _setPhase(ShutterPhase.capturing);
    // 位置和拍照同時取，不讓快門等定位；逾時就沒有 GPS。
    final location = _locationIfConsented();
    final taken = <CapturedPhoto>[];
    try {
      for (var i = 0; i < _burst; i++) {
        // 觸覺回饋失敗（裝置不支援）不影響拍照。
        unawaited(_haptic().catchError((Object _) {}));
        taken.addAll(await _camera.capture());
        _shotsTaken = taken.length;
        if (!_disposed) notifyListeners();
      }
    } catch (_) {
      // 連拍到一半失敗：保留已拍到的，一張都沒有才算失敗。
      if (taken.isEmpty) {
        _setPhase(ShutterPhase.idle);
        return const ShutterFailed();
      }
    }
    try {
      final stored = await _store.adopt(taken);
      await _writeMetadata(stored, await location);
      return ShutterCaptured(stored);
    } catch (_) {
      return const ShutterFailed();
    } finally {
      _setPhase(ShutterPhase.idle);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final sub = _subscription;
    _subscription = null;
    unawaited(sub?.cancel());
    final done = _countdownDone;
    if (done != null && !done.isCompleted) done.complete(false);
    super.dispose();
  }
}
