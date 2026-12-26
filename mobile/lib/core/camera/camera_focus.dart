import 'dart:ui';

/// 曝光補償（EV）可調的範圍。
class ExposureRange {
  const ExposureRange(this.min, this.max);

  final double min;
  final double max;

  bool get isFixed => max <= min;
}

/// 手點對焦與調整亮度（#86）。
///
/// 獨立於 `CameraService` 之外，和 `LensSwitchable` 一樣用 `camera is FocusExposureCapable`
/// 判斷；stub 不實作，畫面就不顯示對焦框與亮度滑桿。
abstract interface class FocusExposureCapable {
  /// 目前開著的相機是否支援；相機未開啟時為 false。
  bool get canFocus;

  /// 預覽影像（直式）的寬／高；畫面用它把點擊位置從 cover 裁切後的畫布換算回影像座標。
  /// 未知時為 null，視為與畫布同形狀。
  double? get previewAspectRatio;

  /// 對 [point]（影像座標 0～1）對焦並以該點測光。
  Future<void> focusAt(Offset point);

  /// 可調的曝光補償範圍。
  Future<ExposureRange> exposureRange();

  /// 設定曝光補償（EV），超出範圍會被截斷。
  Future<void> setExposureOffset(double ev);

  /// 回到自動對焦、自動測光、EV 0。換鏡頭或重開相機時呼叫。
  Future<void> resetFocusExposure();
}

/// 支援對焦與曝光的相機裝置；`PluginCameraService` 會把呼叫轉給目前開著的裝置。
abstract interface class FocusExposureCameraDevice {
  double? get previewAspectRatio;
  Future<void> focusAt(Offset point);
  Future<ExposureRange> exposureRange();
  Future<void> setExposureOffset(double ev);
  Future<void> resetFocusExposure();
}

/// 畫布上的位置換算回影像的 0～1 座標：預覽以 `BoxFit.cover` 放大置中，
/// 這是 `LivePoseSkeletonPainter.project` 的反運算。[aspectRatio] 是影像寬／高。
Offset canvasToImagePoint(Offset p, Size size, double? aspectRatio) {
  if (aspectRatio == null || aspectRatio <= 0 || size.isEmpty) {
    return Offset(
      (p.dx / size.width).clamp(0.0, 1.0),
      (p.dy / size.height).clamp(0.0, 1.0),
    );
  }
  final canvasRatio = size.width / size.height;
  double width, height;
  if (canvasRatio > aspectRatio) {
    width = size.width;
    height = size.width / aspectRatio;
  } else {
    height = size.height;
    width = size.height * aspectRatio;
  }
  final dx = (size.width - width) / 2;
  final dy = (size.height - height) / 2;
  return Offset(
    ((p.dx - dx) / width).clamp(0.0, 1.0),
    ((p.dy - dy) / height).clamp(0.0, 1.0),
  );
}
