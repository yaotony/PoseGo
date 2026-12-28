import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart' as mp;

import 'camera_frames.dart';
import 'pose_detection_thresholds.dart';

/// 模型輸出的一個關鍵點，座標以「送進模型的畫面」為基準（0–1，未旋轉）。
@immutable
class RawPoseLandmark {
  const RawPoseLandmark({
    required this.x,
    required this.y,
    this.z = 0,
    this.visibility,
    this.presence,
  });

  final double x;
  final double y;
  final double z;
  final double? visibility;
  final double? presence;
}

/// 一次 live stream 偵測的結果。
@immutable
class RawPoseResult {
  const RawPoseResult({
    required this.timestampMilliseconds,
    required this.poses,
  });

  /// 對應 [PoseLandmarkerBackend.detectAsync] 傳入的時間戳。
  final int timestampMilliseconds;

  /// 每個人一組關鍵點；沒偵測到人時是空的。
  final List<List<RawPoseLandmark>> poses;
}

/// 姿勢模型的接縫：正式版包 `mediapipe_vision`，單元測試以假模型輸出替換。
abstract class PoseLandmarkerBackend {
  /// 載入原生庫與模型。裝置不支援或模型不存在時丟出例外。
  Future<void> open();

  /// 偵測結果（live stream 模式，非同步回傳）。
  Stream<RawPoseResult> get results;

  /// 送一張相機畫面。忙碌時實作可丟棄畫面；被丟的畫面不做格式轉換。
  void detectAsync(
    CameraImage image, {
    required int timestampMilliseconds,
    required int rotationDegrees,
  });

  /// 釋放原生資源（MediaPipe 在這時上傳使用量 metrics，見 DATA_PRIVACY_SECURITY）。
  Future<void> close();
}

/// 以官方 `mediapipe_vision` 實作的 [PoseLandmarkerBackend]：
/// lite 模型、CPU、單人、live stream 模式。
class MediaPipeLandmarkerBackend implements PoseLandmarkerBackend {
  MediaPipeLandmarkerBackend();

  final StreamController<RawPoseResult> _results =
      StreamController<RawPoseResult>.broadcast();
  mp.PoseLandmarker? _task;
  StreamSubscription<mp.PoseLandmarkerResult>? _subscription;

  @override
  Stream<RawPoseResult> get results => _results.stream;

  @override
  Future<void> open() async {
    if (_task != null) return;
    // 模型由 tool/fetch_pose_model.sh 打包進 App；不存在時 create 丟出
    // RuntimeUnavailableException，呼叫端顯示「即時教練暫停」。
    final task = await mp.PoseLandmarker.create(
      mp.PoseLandmarkerOptions(
        model: mp.VisionModels.poseLandmarker,
        runningMode: mp.RunningMode.liveStream,
        delegate: mp.Delegate.cpu,
        numPoses: 1,
        // 門檻集中在 pose_detection_thresholds.dart（目前等於官方預設 0.5）。
        minPoseDetectionConfidence: kPoseMinDetectionConfidence,
        minPosePresenceConfidence: kPoseMinPresenceConfidence,
        minTrackingConfidence: kPoseMinTrackingConfidence,
      ),
    );
    _task = task;
    _subscription = task.results.listen(
      (result) {
        final ts = result.timestampMilliseconds;
        if (ts == null) return;
        _results.add(
          RawPoseResult(
            timestampMilliseconds: ts,
            poses: [
              for (final pose in result.poseLandmarks)
                [
                  for (final l in pose)
                    RawPoseLandmark(
                      x: l.x,
                      y: l.y,
                      z: l.z,
                      visibility: l.visibility,
                      presence: l.presence,
                    ),
                ],
            ],
          ),
        );
      },
      onError: (Object error, StackTrace stack) {
        if (!_results.isClosed) _results.addError(error, stack);
      },
    );
  }

  @override
  void detectAsync(
    CameraImage image, {
    required int timestampMilliseconds,
    required int rotationDegrees,
  }) {
    final task = _task;
    if (task == null) return;
    task.detectAsync(
      // 只有真正被處理的畫面才做格式轉換；MediaPipe 忙碌時丟掉的畫面不轉換。
      mp.VisionImage.deferred(() => visionImageFromCamera(image)),
      timestampMilliseconds: timestampMilliseconds,
      rotationDegrees: rotationDegrees,
    );
  }

  @override
  Future<void> close() async {
    final task = _task;
    _task = null;
    await _subscription?.cancel();
    _subscription = null;
    await task?.dispose();
  }
}

/// 把相機畫面複製成 MediaPipe 的輸入，不旋轉。
///
/// iOS 是 BGRA8888，直接帶 row padding 交給 MediaPipe；
/// Android 是 YUV_420_888，在 Dart 降取樣並轉成 RGBA。
mp.VisionImage visionImageFromCamera(CameraImage image) {
  if (image.format.group == ImageFormatGroup.bgra8888 &&
      image.planes.length == 1) {
    final plane = image.planes.single;
    return mp.VisionImage.fromPixels(
      pixels: plane.bytes,
      width: image.width,
      height: image.height,
      bytesPerRow: plane.bytesPerRow,
      format: mp.VisionPixelFormat.bgra,
    );
  }
  if (image.format.group == ImageFormatGroup.yuv420 &&
      image.planes.length == 3) {
    final planes = image.planes;
    final step = downscaleStepFor(image.width, image.height);
    return mp.VisionImage.fromPixels(
      pixels: yuv420ToRgba(
        width: image.width,
        height: image.height,
        y: planes[0].bytes,
        u: planes[1].bytes,
        v: planes[2].bytes,
        yRowStride: planes[0].bytesPerRow,
        uvRowStride: planes[1].bytesPerRow,
        vRowStride: planes[2].bytesPerRow,
        yPixelStride: planes[0].bytesPerPixel ?? 1,
        uvPixelStride: planes[1].bytesPerPixel ?? 1,
        vPixelStride: planes[2].bytesPerPixel ?? 1,
        step: step,
      ),
      width: (image.width + step - 1) ~/ step,
      height: (image.height + step - 1) ~/ step,
      format: mp.VisionPixelFormat.rgba,
    );
  }
  throw StateError('不支援的相機格式：${image.format.group}');
}
