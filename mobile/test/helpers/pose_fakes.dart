import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart'
    show CameraImageData, CameraImageFormat, CameraImagePlane;
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:posego/core/pose/blazepose_topology.dart';
import 'package:posego/core/pose/camera_frame_source.dart';
import 'package:posego/core/pose/coach/pose_matcher.dart' show BodyPoint;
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

/// 面向鏡頭站立的人形（33 個關鍵點，送進模型的畫面座標）。
///
/// 預設人形高度約佔畫面 0.78；[scale] 以 [center] 為中心縮放，[visibility] 是所有點的
/// 信心值，[coreVisibility] 只改雙肩、雙髖，[overrides] 指定個別點的信心值。
/// 被拍的人面向鏡頭時，他的左側在畫面右側（x 較大）。
List<RawPoseLandmark> standingPersonRaw({
  double scale = 1,
  ({double x, double y}) center = (x: 0.5, y: 0.53),
  double visibility = 0.95,
  double? coreVisibility,
  Map<int, double> overrides = const {},
}) {
  const layout = <int, (double, double)>{
    BlazePose.nose: (0.50, 0.15),
    BlazePose.leftEyeInner: (0.51, 0.14),
    BlazePose.leftEye: (0.52, 0.14),
    BlazePose.leftEyeOuter: (0.53, 0.14),
    BlazePose.rightEyeInner: (0.49, 0.14),
    BlazePose.rightEye: (0.48, 0.14),
    BlazePose.rightEyeOuter: (0.47, 0.14),
    BlazePose.leftEar: (0.54, 0.15),
    BlazePose.rightEar: (0.46, 0.15),
    BlazePose.mouthLeft: (0.52, 0.18),
    BlazePose.mouthRight: (0.48, 0.18),
    BlazePose.leftShoulder: (0.60, 0.30),
    BlazePose.rightShoulder: (0.40, 0.30),
    BlazePose.leftElbow: (0.65, 0.45),
    BlazePose.rightElbow: (0.35, 0.45),
    BlazePose.leftWrist: (0.67, 0.58),
    BlazePose.rightWrist: (0.33, 0.58),
    BlazePose.leftPinky: (0.68, 0.61),
    BlazePose.rightPinky: (0.32, 0.61),
    BlazePose.leftIndex: (0.67, 0.62),
    BlazePose.rightIndex: (0.33, 0.62),
    BlazePose.leftThumb: (0.66, 0.60),
    BlazePose.rightThumb: (0.34, 0.60),
    BlazePose.leftHip: (0.56, 0.58),
    BlazePose.rightHip: (0.44, 0.58),
    BlazePose.leftKnee: (0.56, 0.75),
    BlazePose.rightKnee: (0.44, 0.75),
    BlazePose.leftAnkle: (0.56, 0.90),
    BlazePose.rightAnkle: (0.44, 0.90),
    BlazePose.leftHeel: (0.55, 0.92),
    BlazePose.rightHeel: (0.45, 0.92),
    BlazePose.leftFootIndex: (0.58, 0.92),
    BlazePose.rightFootIndex: (0.42, 0.92),
  };
  const core = {
    BlazePose.leftShoulder,
    BlazePose.rightShoulder,
    BlazePose.leftHip,
    BlazePose.rightHip,
  };
  return [
    for (var i = 0; i < BlazePose.landmarkCount; i++)
      RawPoseLandmark(
        x: center.x + (layout[i]!.$1 - 0.5) * scale,
        y: center.y + (layout[i]!.$2 - 0.53) * scale,
        visibility:
            overrides[i] ??
            (core.contains(i) ? coreVisibility ?? visibility : visibility),
      ),
  ];
}

/// 實機 #114 的誤判：畫面沒有人，模型仍在右上角回傳一副小骨架，
/// 而且軀幹的信心值只勉強過模型自己的門檻（0.5）。
List<RawPoseLandmark> paperFalsePositiveRaw() => standingPersonRaw(
  scale: 0.22,
  center: (x: 0.85, y: 0.15),
  visibility: 0.6,
  coreVisibility: 0.52,
);

/// 依 [BodyPoints]（12 個主要關節）組出模型輸出：其餘 21 點信心值為 0
/// （不畫、不算進外框）。[coreVisibility] 只改雙肩、雙髖。
List<RawPoseLandmark> rawPoseFromPoints(
  Map<int, BodyPoint> points, {
  double visibility = 0.95,
  double? coreVisibility,
}) {
  const core = {
    BlazePose.leftShoulder,
    BlazePose.rightShoulder,
    BlazePose.leftHip,
    BlazePose.rightHip,
  };
  final anchor = points[BlazePose.leftShoulder]!;
  return [
    for (var i = 0; i < BlazePose.landmarkCount; i++)
      if (points[i] case final BodyPoint p)
        RawPoseLandmark(
          x: p.x,
          y: p.y,
          visibility: core.contains(i)
              ? coreVisibility ?? visibility
              : visibility,
        )
      else
        RawPoseLandmark(x: anchor.x, y: anchor.y, visibility: 0),
  ];
}

/// 把模型輸出原樣轉成 [PoseLandmark]（送進模型的畫面已是正向、不鏡像時，
/// 例如 iOS 後鏡頭直拿，座標不變），給過濾器的單元測試用。
List<PoseLandmark> asPoseLandmarks(List<RawPoseLandmark> raw) => [
  for (var i = 0; i < raw.length; i++)
    PoseLandmark(
      index: i,
      x: raw[i].x,
      y: raw[i].y,
      confidence: raw[i].visibility ?? 0,
    ),
];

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
