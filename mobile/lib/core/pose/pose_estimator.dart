import 'dart:async';

import 'package:flutter/foundation.dart';

/// 單一身體關鍵點。
///
/// 座標以預覽畫面為基準正規化到 0–1；[index] 依實際採用的姿勢模型拓撲而定，
/// 由 adapter 負責對應，畫面與比對邏輯不直接依賴特定模型。
@immutable
class PoseLandmark {
  const PoseLandmark({
    required this.index,
    required this.x,
    required this.y,
    this.z = 0,
    required this.confidence,
  });

  final int index;
  final double x;
  final double y;
  final double z;

  /// 0–1 的可信度。
  final double confidence;
}

/// 一個畫面的姿勢辨識結果。
@immutable
class PoseFrame {
  const PoseFrame({required this.landmarks, required this.timestamp});

  final List<PoseLandmark> landmarks;
  final DateTime timestamp;

  /// 只保留可信度達到 [threshold] 的關鍵點。
  List<PoseLandmark> landmarksAbove(double threshold) =>
      landmarks.where((l) => l.confidence >= threshold).toList(growable: false);
}

/// 裝置端姿勢辨識的抽象介面。
///
/// 實作必須在手機上執行，不得把相機畫面或關鍵點送出裝置（除非另行取得同意）。
/// AI 失效時拍照功能不得中斷：呼叫端要能在沒有任何 [PoseFrame] 的情況下運作。
abstract class PoseEstimator {
  /// 低於此可信度的關鍵點不應用於即時修正提示，範圍 0–1。
  double get confidenceThreshold;
  set confidenceThreshold(double value);

  /// 是否正在辨識。
  bool get isRunning;

  /// 辨識結果的 broadcast stream。
  Stream<PoseFrame> get frames;

  /// 開始辨識。
  Future<void> start();

  /// 停止辨識，可再次 [start]。
  Future<void> stop();

  /// 釋放資源，之後不可再使用。
  Future<void> dispose();
}

/// 不接任何模型的 stub。
///
/// 預設不發出任何結果；測試可傳入 [scriptedFrames]，在 [start] 時依序發出。
class StubPoseEstimator implements PoseEstimator {
  StubPoseEstimator({
    double confidenceThreshold = 0.5,
    List<PoseFrame> scriptedFrames = const [],
  }) : _scriptedFrames = List.unmodifiable(scriptedFrames) {
    this.confidenceThreshold = confidenceThreshold;
  }

  final List<PoseFrame> _scriptedFrames;
  final StreamController<PoseFrame> _controller =
      StreamController<PoseFrame>.broadcast();

  double _threshold = 0.5;
  bool _running = false;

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
  Stream<PoseFrame> get frames => _controller.stream;

  @override
  Future<void> start() async {
    if (_running) return;
    _running = true;
    for (final frame in _scriptedFrames) {
      _controller.add(frame);
    }
  }

  @override
  Future<void> stop() async {
    _running = false;
  }

  @override
  Future<void> dispose() async {
    _running = false;
    await _controller.close();
  }
}
