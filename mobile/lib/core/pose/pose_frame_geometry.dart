/// 姿勢座標所依據的畫面形狀，疊圖用來對齊以 cover 方式裁切的預覽。
///
/// 獨立於 `PoseEstimator` 之外，讓該介面維持不變：畫面以
/// `estimator is PoseFrameGeometry` 判斷是否提供；不提供時視為與預覽同形狀。
abstract interface class PoseFrameGeometry {
  /// 最近一張畫面轉正後的寬／高；尚未收到畫面時為 null。
  double? get frameAspectRatio;
}
