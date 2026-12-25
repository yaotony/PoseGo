import 'package:flutter/foundation.dart';

/// 即時姿勢教練（裝置端 MediaPipe）的使用者設定。
///
/// 關閉時拍攝畫面不建立 MediaPipe task，因此也不會產生 MediaPipe 使用量 metrics
/// （見 docs/DATA_PRIVACY_SECURITY.md）。目前只存在記憶體，App 重開會回到預設值；
/// 持久化與首次使用前的同意流程待 owner 決定後另開 issue。
class LiveCoachSettings {
  LiveCoachSettings({bool enabled = true}) : enabled = ValueNotifier(enabled);

  /// 是否啟用即時教練。
  final ValueNotifier<bool> enabled;
}
