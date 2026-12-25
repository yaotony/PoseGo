import 'package:flutter/services.dart';

/// 讀取裝置型號、熱狀態、電量與本程序 CPU 時間。
///
/// 原生端：
/// - Android：android/app/src/main/kotlin/.../MainActivity.kt
///   （PowerManager.currentThermalStatus、getThermalHeadroom、BatteryManager、
///   Process.getElapsedCpuTime）
/// - iOS：ios/Runner/AppDelegate.swift
///   （ProcessInfo.thermalState、UIDevice 電量、getrusage）
///
/// 只讀本機狀態，沒有任何網路呼叫。
class DeviceMetrics {
  const DeviceMetrics();

  static const MethodChannel _channel = MethodChannel('posego_spike/device');

  /// `{platform, manufacturer, model, osVersion, ...}`；原生端不存在時回傳空 map。
  Future<Map<String, Object?>> deviceInfo() => _call('deviceInfo');

  /// `{thermalState, batteryLevel, charging, processCpuMs, ...}`。
  ///
  /// thermalState 統一成小寫字串：
  /// iOS 為 nominal／fair／serious／critical；
  /// Android 為 none／light／moderate／severe／critical／emergency／shutdown
  /// （API 29 以下為 unavailable）。
  Future<Map<String, Object?>> snapshot() => _call('snapshot');

  Future<Map<String, Object?>> _call(String method) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(method);
      return result ?? const {};
    } on MissingPluginException {
      return const {};
    } on PlatformException catch (error) {
      return {'error': error.message};
    }
  }
}
