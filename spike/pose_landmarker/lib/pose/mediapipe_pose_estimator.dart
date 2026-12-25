import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart' as mp;

import '../core/pose/pose_estimator.dart';
import 'blazepose_topology.dart';
import 'camera_frames.dart';

/// 模型變體。lite 由 `dart run mediapipe_core:bundle_models` 打包（官方釘選版本）；
/// full／heavy 需先執行 tool/download_models.sh 放到 assets/models/。
enum PoseModelVariant {
  lite('lite', null),
  full('full', 'assets/models/pose_landmarker_full.task'),
  heavy('heavy', 'assets/models/pose_landmarker_heavy.task');

  const PoseModelVariant(this.id, this.assetPath);
  final String id;
  final String? assetPath;
}

/// 每個回來的結果（不論有沒有偵測到人）附帶的量測值。
@immutable
class PoseSample {
  const PoseSample({
    required this.frame,
    required this.resultMicros,
    required this.latencyMs,
    this.conversionMs,
    this.inferenceMs,
  });

  /// 偵測到人時的姿勢；沒偵測到為 null。
  final PoseFrame? frame;
  final int resultMicros;
  final double latencyMs;
  final double? conversionMs;
  final double? inferenceMs;
}

class _Pending {
  _Pending(this.arrivedMicros, this.rotationDegrees, this.mirror);
  final int arrivedMicros;
  final int rotationDegrees;
  final bool mirror;
  double? conversionMs;
  int? startedMicros;
}

/// 以官方 `mediapipe_vision` 套件實作 [PoseEstimator]。
///
/// 相機由呼叫端建立與釋放；[start] 開始讀取相機 image stream，[stop] 停止讀取。
/// 畫面只在記憶體中轉換後交給裝置上的 MediaPipe，不存檔、不上傳。
class MediaPipePoseEstimator implements PoseEstimator {
  MediaPipePoseEstimator({
    required this.camera,
    required this.platform,
    this.variant = PoseModelVariant.lite,
    mp.Delegate delegate = mp.Delegate.cpu,
    double confidenceThreshold = 0.5,
  }) : requestedDelegate = delegate {
    this.confidenceThreshold = confidenceThreshold;
    _clock.start();
  }

  /// 由呼叫端建立、初始化與釋放的相機。
  final CameraController camera;

  /// 決定旋轉與鏡像規則的平台。
  final TargetPlatform platform;
  final PoseModelVariant variant;
  final mp.Delegate requestedDelegate;

  final Stopwatch _clock = Stopwatch();
  final StreamController<PoseFrame> _frames =
      StreamController<PoseFrame>.broadcast();
  final StreamController<PoseSample> _samples =
      StreamController<PoseSample>.broadcast();
  final Map<int, _Pending> _pending = {};

  mp.PoseLandmarker? _task;
  StreamSubscription<mp.PoseLandmarkerResult>? _results;
  double _threshold = 0.5;
  bool _running = false;
  bool _disposed = false;
  int _lastTimestamp = -1;

  /// 實際使用的 delegate（GPU 建立失敗時會退回 CPU）。
  mp.Delegate? activeDelegate;

  /// GPU 退回 CPU 的原因。
  String? delegateFallbackReason;

  /// MediaPipe runtime 版本（capability query 回報）。
  String? runtimeVersion;

  /// 相機送進來的畫面數。
  int cameraFrames = 0;

  /// 最近一個畫面轉正後的尺寸（寬、高），用來算寬高比。
  (int, int)? uprightFrameSize;

  /// 最近一個畫面的旋轉角度。
  int lastRotationDegrees = 0;

  /// MediaPipe live stream 因忙碌而丟掉的畫面數。
  int get droppedFrames => _task?.droppedFrames ?? 0;

  /// 單調時鐘（微秒），與 [PoseSample.resultMicros] 同一個基準。
  int get nowMicros => _clock.elapsedMicroseconds;

  /// 每個結果的量測值。
  Stream<PoseSample> get samples => _samples.stream;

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
  Future<void> start() async {
    if (_disposed) throw StateError('已 dispose');
    if (_running) return;
    _task ??= await _createTask();
    _results ??= _task!.results.listen(_onResult, onError: _onError);
    _running = true;
    await camera.startImageStream(_onFrame);
  }

  @override
  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    if (camera.value.isStreamingImages) {
      await camera.stopImageStream();
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    await _task?.dispose();
    await _results?.cancel();
    await _frames.close();
    await _samples.close();
  }

  Future<mp.PoseLandmarker> _createTask() async {
    final capabilities = await mp.queryPoseLandmarkerCapabilities();
    runtimeVersion = capabilities.runtimeVersion;
    var delegate = requestedDelegate;
    if (delegate == mp.Delegate.gpu &&
        !capabilities.supportedDelegates.contains(mp.Delegate.gpu)) {
      delegateFallbackReason =
          capabilities.unavailableReasons[mp.Delegate.gpu] ?? '此平台不提供 GPU';
      delegate = mp.Delegate.cpu;
    }
    final modelBytes = await _modelBytes();
    mp.PoseLandmarkerOptions options(mp.Delegate d) => mp.PoseLandmarkerOptions(
      model: modelBytes == null ? mp.VisionModels.poseLandmarker : null,
      modelBytes: modelBytes,
      runningMode: mp.RunningMode.liveStream,
      delegate: d,
      numPoses: 1,
    );
    try {
      final task = await mp.PoseLandmarker.create(options(delegate));
      activeDelegate = delegate;
      return task;
    } on mp.TaskException catch (error) {
      if (delegate != mp.Delegate.gpu || !error.gpuUnavailable) rethrow;
      delegateFallbackReason = error.message;
      activeDelegate = mp.Delegate.cpu;
      return mp.PoseLandmarker.create(options(mp.Delegate.cpu));
    }
  }

  Future<Uint8List?> _modelBytes() async {
    final path = variant.assetPath;
    if (path == null) return null;
    try {
      final data = await rootBundle.load(path);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } on FlutterError {
      throw StateError(
        '找不到 $path。請先在 spike/pose_landmarker 執行 '
        'tool/download_models.sh ${variant.id}，再重新建置。',
      );
    }
  }

  void _onFrame(CameraImage image) {
    if (!_running || _disposed) return;
    final task = _task;
    if (task == null) return;
    // 時間戳必須嚴格遞增；同一毫秒抵達的畫面往後推 1 ms。
    final timestamp = math.max(_clock.elapsedMilliseconds, _lastTimestamp + 1);
    _lastTimestamp = timestamp;
    final description = camera.description;
    final isFront = description.lensDirection == CameraLensDirection.front;
    final rotation = uprightRotationDegrees(
      platform: platform,
      width: image.width,
      height: image.height,
      sensorOrientation: description.sensorOrientation,
      isFrontCamera: isFront,
      deviceOrientation: camera.value.deviceOrientation,
    );
    lastRotationDegrees = rotation;
    uprightFrameSize = rotation == 90 || rotation == 270
        ? (image.height, image.width)
        : (image.width, image.height);
    final pending = _pending[timestamp] = _Pending(
      _clock.elapsedMicroseconds,
      rotation,
      previewIsMirrored(platform: platform, isFrontCamera: isFront),
    );
    cameraFrames++;
    // 只有真正被處理的畫面才做格式轉換；被丟掉的畫面不轉換。
    final frame = mp.VisionImage.deferred(() {
      final conversion = Stopwatch()..start();
      final converted = visionImageFromCamera(image);
      pending
        ..conversionMs = conversion.elapsedMicroseconds / 1000
        ..startedMicros = _clock.elapsedMicroseconds;
      return converted;
    });
    try {
      task.detectAsync(
        frame,
        timestampMilliseconds: timestamp,
        rotationDegrees: rotation,
      );
    } catch (error) {
      _onError(error);
    }
  }

  void _onResult(mp.PoseLandmarkerResult result) {
    final now = _clock.elapsedMicroseconds;
    final ts = result.timestampMilliseconds;
    final pending = ts == null ? null : _pending.remove(ts);
    // 比這個結果早、還沒回來的畫面都已被丟掉。
    if (ts != null) _pending.removeWhere((key, _) => key < ts);
    if (pending == null) return;

    PoseFrame? frame;
    if (result.poseLandmarks.isNotEmpty) {
      final pose = result.poseLandmarks.first;
      frame = PoseFrame(
        timestamp: DateTime.now(),
        landmarks: [
          for (var i = 0; i < pose.length; i++)
            _toLandmark(i, pose[i], pending),
        ],
      );
      _frames.add(frame);
    }
    _samples.add(
      PoseSample(
        frame: frame,
        resultMicros: now,
        latencyMs: (now - pending.arrivedMicros) / 1000,
        conversionMs: pending.conversionMs,
        inferenceMs: pending.startedMicros == null
            ? null
            : (now - pending.startedMicros!) / 1000,
      ),
    );
  }

  PoseLandmark _toLandmark(int index, mp.NormalizedLandmark l, _Pending p) {
    final (x, y) = toPreviewCoordinates(
      l.x,
      l.y,
      rotationDegrees: p.rotationDegrees,
      mirror: p.mirror,
    );
    return PoseLandmark(
      index: index,
      x: x,
      y: y,
      z: l.z,
      confidence: (l.visibility ?? l.presence ?? 0).clamp(0.0, 1.0),
    );
  }

  void _onError(Object error) {
    if (!_samples.isClosed) _samples.addError(error);
    unawaited(stop());
  }
}

/// [landmarks] 的平均信心值；[indices] 為 null 時算全部。
double? meanConfidence(List<PoseLandmark> landmarks, [List<int>? indices]) {
  final picked = indices == null
      ? landmarks
      : [
          for (final l in landmarks)
            if (indices.contains(l.index)) l,
        ];
  if (picked.isEmpty) return null;
  return picked.map((l) => l.confidence).reduce((a, b) => a + b) /
      picked.length;
}

/// 12 個主要關節的平均信心值。
double? meanKeyConfidence(List<PoseLandmark> landmarks) =>
    meanConfidence(landmarks, BlazePose.keyBodyLandmarks);

/// 不需要相機的自我檢查：用 [variant] 建立 image 模式的 PoseLandmarker，
/// 對一張合成的灰色影像（沒有人）跑一次偵測，確認原生庫與模型可以載入執行。
/// 回傳給人看的摘要；失敗時丟出原本的例外。
Future<String> mediaPipeSelfTest(
  PoseModelVariant variant, {
  mp.Delegate delegate = mp.Delegate.cpu,
}) async {
  final watch = Stopwatch()..start();
  final capabilities = await mp.queryPoseLandmarkerCapabilities();
  Uint8List? bytes;
  if (variant.assetPath case final path?) {
    final data = await rootBundle.load(path);
    bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
  final task = await mp.PoseLandmarker.create(
    mp.PoseLandmarkerOptions(
      model: bytes == null ? mp.VisionModels.poseLandmarker : null,
      modelBytes: bytes,
      delegate: delegate,
    ),
  );
  final createdMs = watch.elapsedMilliseconds;
  try {
    const size = 256;
    final pixels = Uint8List(size * size * 4)
      ..fillRange(0, size * size * 4, 128);
    final detectWatch = Stopwatch()..start();
    final result = await task.detect(
      mp.VisionImage.fromPixels(
        pixels: pixels,
        width: size,
        height: size,
        format: mp.VisionPixelFormat.rgba,
      ),
    );
    return 'MediaPipe ${capabilities.runtimeVersion}，${variant.id}／${delegate.name}：'
        '建立 $createdMs ms，偵測 ${detectWatch.elapsedMilliseconds} ms，'
        '找到 ${result.poseLandmarks.length} 人（合成灰圖，預期 0）';
  } finally {
    await task.dispose();
  }
}
