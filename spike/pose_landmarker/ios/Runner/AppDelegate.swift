import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DeviceMetricsPlugin") {
      DeviceMetricsPlugin.register(with: registrar)
    }
  }
}

/// spike 用的裝置資訊 channel（posego_spike/device）。只讀本機狀態，沒有網路呼叫。
final class DeviceMetricsPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "posego_spike/device", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(DeviceMetricsPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "deviceInfo": result(deviceInfo())
    case "snapshot": result(snapshot())
    default: result(FlutterMethodNotImplemented)
    }
  }

  /// 型號代碼，例如 iPhone15,2（UIDevice.model 只會回傳 "iPhone"）。
  private func modelIdentifier() -> String {
    var info = utsname()
    uname(&info)
    return withUnsafeBytes(of: &info.machine) { raw in
      String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
    }
  }

  private func deviceInfo() -> [String: Any?] {
    let device = UIDevice.current
    return [
      "platform": "ios",
      "manufacturer": "Apple",
      "model": modelIdentifier(),
      "deviceKind": device.model,
      "osVersion": device.systemVersion,
      "cpuCores": ProcessInfo.processInfo.activeProcessorCount,
      "lowPowerMode": ProcessInfo.processInfo.isLowPowerModeEnabled,
    ]
  }

  private func snapshot() -> [String: Any?] {
    let thermal: String
    switch ProcessInfo.processInfo.thermalState {
    case .nominal: thermal = "nominal"
    case .fair: thermal = "fair"
    case .serious: thermal = "serious"
    case .critical: thermal = "critical"
    @unknown default: thermal = "unknown"
    }
    let device = UIDevice.current
    device.isBatteryMonitoringEnabled = true
    let level = device.batteryLevel  // -1 代表無法取得（例如模擬器）
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    let cpuMs =
      Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) * 1000
      + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1000
    return [
      "thermalState": thermal,
      "batteryLevel": level < 0 ? nil : Int((level * 100).rounded()),
      "charging": device.batteryState == .charging || device.batteryState == .full,
      "lowPowerMode": ProcessInfo.processInfo.isLowPowerModeEnabled,
      "processCpuMs": cpuMs,
    ]
  }
}
