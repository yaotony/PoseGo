import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart'
    show CameraImageData, CameraImageFormat, CameraImagePlane;
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:posego/core/pose/blazepose_topology.dart';
import 'package:posego/core/pose/camera_frame_source.dart';
import 'package:posego/core/pose/pose_estimator.dart';
import 'package:posego/core/pose/pose_landmarker_backend.dart';

/// 建立一張假的 YUV 相機畫面（內容不重要，只有尺寸）。
CameraImage fakeCameraImage({int width = 640, int height = 480}) =>
    CameraImage.fromPlatformInterface(
      CameraImageData(
        format: const CameraImageFormat(ImageFormatGroup.yuv420, raw: 35),
        width: width,
        height: height,
        planes: [
          CameraImagePlane(
            bytes: Uint8List(1),
            bytesPerRow: width,
            bytesPerPixel: 1,
          ),
        ],
      ),
    );

CameraFrame fakeCameraFrame({
  int width = 640,
  int height = 480,
  int sensorOrientation = 90,
  bool isFrontCamera = false,
  DeviceOrientation deviceOrientation = DeviceOrientation.portraitUp,
}) => CameraFrame(
  image: fakeCameraImage(width: width, height: height),
  sensorOrientation: sensorOrientation,
  isFrontCamera: isFrontCamera,
  deviceOrientation: deviceOrientation,
);

/// 記錄 detectAsync 呼叫、由測試決定輸出的假模型。
class FakePoseBackend implements PoseLandmarkerBackend {
  FakePoseBackend({this.openError});

  /// 設定後 [open] 丟出它，模擬裝置不支援或模型不存在。
  Object? openError;

  /// 設定後 [open] 等它完成，模擬模型載入很慢。
  Completer<void>? openGate;

  final StreamController<RawPoseResult> _results =
      StreamController<RawPoseResult>.broadcast(sync: true);
  final List<({int timestamp, int rotation})> detections = [];
  int openCalls = 0;
  bool closed = false;

  @override
  Stream<RawPoseResult> get results => _results.stream;

  @override
  Future<void> open() async {
    openCalls++;
    await openGate?.future;
    final error = openError;
    if (error != null) throw error;
  }

  @override
  void detectAsync(
    CameraImage image, {
    required int timestampMilliseconds,
    required int rotationDegrees,
  }) {
    detections.add((
      timestamp: timestampMilliseconds,
      rotation: rotationDegrees,
    ));
  }

  /// 對第 [detection] 次送進來的畫面回傳 [poses]。
  void emit(int detection, List<List<RawPoseLandmark>> poses) => _results.add(
    RawPoseResult(
      timestampMilliseconds: detections[detection].timestamp,
      poses: poses,
    ),
  );

  void fail(Object error) => _results.addError(error);

  @override
  Future<void> close() async {
    closed = true;
  }
}

/// 由測試推送畫面的假來源。
class FakeFrameSource implements CameraFrameSource {
  void Function(CameraFrame frame)? listener;
  void Function(Object error)? onError;
  int starts = 0;
  int stops = 0;

  bool get streaming => listener != null;

  @override
  Future<void> startFrameStream(
    void Function(CameraFrame frame) onFrame, {
    void Function(Object error)? onError,
  }) async {
    starts++;
    listener = onFrame;
    this.onError = onError;
  }

  @override
  Future<void> stopFrameStream() async {
    stops++;
    listener = null;
    onError = null;
  }

  void push(CameraFrame frame) => listener?.call(frame);
}

/// 33 個關鍵點都相同的假模型輸出。
List<RawPoseLandmark> uniformPose({
  double x = 0.5,
  double y = 0.5,
  double visibility = 0.9,
}) => List.generate(
  BlazePose.landmarkCount,
  (_) => RawPoseLandmark(x: x, y: y, visibility: visibility),
);

/// 33 個關鍵點都有信心值的假人形（已是預覽座標），給疊圖測試用。
PoseFrame standingPoseFrame() => PoseFrame(
  timestamp: DateTime.utc(2026, 12, 25),
  landmarks: [
    for (var i = 0; i < BlazePose.landmarkCount; i++)
      PoseLandmark(
        index: i,
        x: 0.3 + (i % 5) * 0.1,
        y: 0.2 + (i % 7) * 0.1,
        confidence: 0.9,
      ),
  ],
);

/// [start] 丟出例外的 estimator，模擬模型載入失敗。
class FailingPoseEstimator extends StubPoseEstimator {
  int startCalls = 0;

  @override
  Future<void> start() async {
    startCalls++;
    throw StateError('模型不存在');
  }
}

/// 由測試推送結果的 estimator。
class ControllablePoseEstimator implements PoseEstimator {
  final StreamController<PoseFrame> _frames =
      StreamController<PoseFrame>.broadcast(sync: true);
  bool _running = false;
  int startCalls = 0;
  int stopCalls = 0;

  @override
  double confidenceThreshold = 0.5;

  @override
  bool get isRunning => _running;

  @override
  Stream<PoseFrame> get frames => _frames.stream;

  @override
  Future<void> start() async {
    startCalls++;
    _running = true;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _running = false;
  }

  @override
  Future<void> dispose() => _frames.close();

  void emit(PoseFrame frame) => _frames.add(frame);
  void fail(Object error) => _frames.addError(error);
}
