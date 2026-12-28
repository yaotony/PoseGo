import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'camera_frame_source.dart';
import 'camera_frames.dart';
import 'person_presence_filter.dart';
import 'pose_estimator.dart';
import 'pose_frame_geometry.dart';
import 'pose_landmarker_backend.dart';

class _Pending {
  const _Pending(this.rotationDegrees, this.mirror);
  final int rotationDegrees;
  final bool mirror;
}

/// 以 MediaPipe Pose Landmarker 實作的 [PoseEstimator]。
///
/// - 畫面來源是 [CameraFrameSource]（正式版是 `PluginCameraService` 的 image stream），
///   模型是 [PoseLandmarkerBackend]（正式版是 `mediapipe_vision`）；兩者都可替換。
/// - [frames] 對每個處理完的畫面發出一個 [PoseFrame]：偵測到人時有 33 個關鍵點
///   （index 依 `BlazePose` 拓撲，座標已轉正、與預覽同向且含鏡像，正規化到 0–1），
///   沒偵測到人時 `landmarks` 是空的，讓畫面能即時清掉骨架並估算處理速度。
/// - 模型回傳的關鍵點要先通過 [PersonPresenceFilter]（核心點信心值、骨架外框大小、
///   連續畫面，門檻見 `pose_detection_thresholds.dart`）才算偵測到人；不通過時同樣
///   發出空的 `landmarks`，避免畫面沒有人時的誤判骨架觸發提示或自動倒數（#114）。
/// - [start] 在模型載入失敗或裝置不支援時丟出例外；執行中出錯會從 [frames]
///   發出 error 並自動停止。兩種情況呼叫端都只要停掉即時教練，拍照不受影響。
/// - 畫面只在記憶體中轉換後交給裝置上的模型，不存檔、不上傳。
class MediaPipePoseEstimator implements PoseEstimator, PoseFrameGeometry {
  MediaPipePoseEstimator({
    required this.source,
    TargetPlatform? platform,
    PoseLandmarkerBackend Function()? createBackend,
    DateTime Function()? now,
    double confidenceThreshold = 0.5,
    PersonPresenceTuning presence = defaultPresence,
  }) : platform = platform ?? defaultTargetPlatform,
       _createBackend = createBackend ?? MediaPipeLandmarkerBackend.new,
       _now = now ?? DateTime.now,
       _presence = PersonPresenceFilter(presence) {
    this.confidenceThreshold = confidenceThreshold;
    _clock.start();
  }

  /// 最多保留多少個還沒回來的畫面資訊；超過就丟掉最舊的。
  static const maxPendingFrames = 64;

  /// 預設的「是不是人」門檻（`pose_detection_thresholds.dart` 的具名常數）。
  static const defaultPresence = PersonPresenceTuning();

  final CameraFrameSource source;

  /// 決定旋轉與鏡像規則的平台。
  final TargetPlatform platform;

  final PoseLandmarkerBackend Function() _createBackend;
  final DateTime Function() _now;
  final Stopwatch _clock = Stopwatch();
  final StreamController<PoseFrame> _frames =
      StreamController<PoseFrame>.broadcast();
  final Map<int, _Pending> _pending = {};
  final PersonPresenceFilter _presence;

  PoseLandmarkerBackend? _backend;
  StreamSubscription<RawPoseResult>? _results;
  double _threshold = 0.5;
  bool _running = false;
  bool _disposed = false;
  int _lastTimestamp = -1;
  double? _aspectRatio;
  Future<void>? _starting;

  @override
  double get confidenceThreshold => _threshold;

  @override
  set confidenceThreshold(double value) {
    if (value < 0 || value > 1) {
      throw RangeError.range(value, 0, 1, 'confidenceThreshold');
    }
    _threshold = value;
  }

  @override
  bool get isRunning => _running;

  @override
  Stream<PoseFrame> get frames => _frames.stream;

  @override
  double? get frameAspectRatio => _aspectRatio;

  @override
  Future<void> start() {
    if (_disposed) return Future.error(StateError('已 dispose'));
    if (_running) return Future<void>.value();
    // 同時呼叫多次時共用同一次啟動，不會建立兩個模型。
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  Future<void> _start() async {
    var backend = _backend;
    if (backend == null) {
      backend = _createBackend();
      try {
        await backend.open();
      } catch (_) {
        await _closeQuietly(backend);
        rethrow;
      }
      if (_disposed) {
        await _closeQuietly(backend);
        throw StateError('已 dispose');
      }
      _backend = backend;
      _results = backend.results.listen(_onResult, onError: _onError);
    }
    _running = true;
    _presence.reset();
    try {
      await source.startFrameStream(_onFrame, onError: _onError);
    } catch (_) {
      _running = false;
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    // 等啟動完成再停，避免停在載入中途、之後又開始送畫面。
    final starting = _starting;
    if (starting != null) {
      try {
        await starting;
      } catch (_) {
        // 啟動失敗時本來就沒有在跑。
      }
    }
    if (!_running) return;
    _running = false;
    _pending.clear();
    _presence.reset();
    await source.stopFrameStream();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    await _results?.cancel();
    final backend = _backend;
    _backend = null;
    if (backend != null) await _closeQuietly(backend);
    await _frames.close();
  }

  void _onFrame(CameraFrame frame) {
    if (!_running || _disposed) return;
    final backend = _backend;
    if (backend == null) return;
    // 時間戳必須嚴格遞增；同一毫秒抵達的畫面往後推 1 ms。
    final timestamp = math.max(_clock.elapsedMilliseconds, _lastTimestamp + 1);
    _lastTimestamp = timestamp;
    final rotation = uprightRotationDegrees(
      platform: platform,
      width: frame.width,
      height: frame.height,
      sensorOrientation: frame.sensorOrientation,
      isFrontCamera: frame.isFrontCamera,
      deviceOrientation: frame.deviceOrientation,
    );
    final sideways = rotation == 90 || rotation == 270;
    final uprightWidth = sideways ? frame.height : frame.width;
    final uprightHeight = sideways ? frame.width : frame.height;
    if (uprightWidth > 0 && uprightHeight > 0) {
      _aspectRatio = uprightWidth / uprightHeight;
    }
    _pending[timestamp] = _Pending(
      rotation,
      previewIsMirrored(platform: platform, isFrontCamera: frame.isFrontCamera),
    );
    while (_pending.length > maxPendingFrames) {
      _pending.remove(_pending.keys.first);
    }
    try {
      backend.detectAsync(
        frame.image,
        timestampMilliseconds: timestamp,
        rotationDegrees: rotation,
      );
    } catch (error) {
      _onError(error);
    }
  }

  void _onResult(RawPoseResult result) {
    if (!_running || _frames.isClosed) return;
    final ts = result.timestampMilliseconds;
    final pending = _pending.remove(ts);
    // 比這個結果早、還沒回來的畫面都已被 MediaPipe 丟掉。
    _pending.removeWhere((key, _) => key < ts);
    if (pending == null) return;
    final pose = result.poses.isEmpty
        ? const <RawPoseLandmark>[]
        : result.poses.first;
    final landmarks = [
      for (var i = 0; i < pose.length; i++) _toLandmark(i, pose[i], pending),
    ];
    _frames.add(
      PoseFrame(
        timestamp: _now(),
        landmarks: _presence.accept(landmarks)
            ? List.unmodifiable(landmarks)
            : const <PoseLandmark>[],
      ),
    );
  }

  PoseLandmark _toLandmark(int index, RawPoseLandmark l, _Pending p) {
    final (x, y) = toPreviewCoordinates(
      l.x,
      l.y,
      rotationDegrees: p.rotationDegrees,
      mirror: p.mirror,
    );
    return PoseLandmark(
      index: index,
      x: x.clamp(0.0, 1.0),
      y: y.clamp(0.0, 1.0),
      z: l.z,
      confidence: (l.visibility ?? l.presence ?? 0).clamp(0.0, 1.0),
    );
  }

  void _onError(Object error) {
    if (!_frames.isClosed) _frames.addError(error);
    unawaited(stop());
  }

  static Future<void> _closeQuietly(PoseLandmarkerBackend backend) async {
    try {
      await backend.close();
    } catch (_) {
      // 釋放失敗不影響拍照；原生資源在 App 結束時回收。
    }
  }
}
