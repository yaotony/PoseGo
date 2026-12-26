import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show DeviceOrientation;

/// 相機 image stream 的一張畫面（感光元件方向），只在記憶體中交給裝置上的模型，
/// 不存檔、不上傳。
@immutable
class CameraFrame {
  const CameraFrame({
    required this.image,
    required this.sensorOrientation,
    required this.isFrontCamera,
    required this.deviceOrientation,
  });

  final CameraImage image;

  /// 感光元件相對裝置自然方向的順時針角度。
  final int sensorOrientation;
  final bool isFrontCamera;

  /// 取得畫面當下的裝置方向。
  final DeviceOrientation deviceOrientation;

  int get width => image.width;
  int get height => image.height;
}

/// 提供相機畫面給姿勢辨識的來源，獨立於 `CameraService` 之外，
/// 讓 `CameraService` 與 `PoseEstimator` 介面都維持不變。
///
/// 實作要在相機重新開啟（回前景、換鏡頭）後自動把同一個 [onFrame] 接回新的相機；
/// 呼叫 [stopFrameStream] 之後不得再呼叫 [onFrame]。
abstract interface class CameraFrameSource {
  /// 開始把畫面送給 [onFrame]；相機還沒開時，等開啟後再開始。
  /// 無法開始串流（例如平台不支援）時呼叫 [onError]，不影響預覽與拍照。
  Future<void> startFrameStream(
    void Function(CameraFrame frame) onFrame, {
    void Function(Object error)? onError,
  });

  /// 停止送畫面。
  Future<void> stopFrameStream();
}
