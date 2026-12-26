/// 前後鏡頭。
enum CameraLens { back, front }

/// 可切換前後鏡頭的相機。
///
/// 獨立於 `CameraService` 之外，讓 `CameraService` 介面維持不變：
/// 畫面以 `camera is LensSwitchable` 判斷是否支援，stub 不實作。
abstract interface class LensSwitchable {
  /// 目前使用的鏡頭。
  CameraLens get lens;

  /// 裝置是否同時有前後鏡頭；初始化前為 false。
  bool get canSwitchLens;

  /// 切換到另一顆鏡頭；已初始化時會重新開啟相機。
  Future<void> switchLens();
}
