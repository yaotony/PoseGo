import 'package:permission_handler/permission_handler.dart' as ph;

/// 相機權限狀態。與平台套件解耦，畫面與服務只認這個 enum。
enum CameraPermissionStatus {
  /// 尚未詢問過，或還沒查詢。
  unknown,

  /// 已允許。
  granted,

  /// 使用者拒絕，仍可再次請求（Android 可再跳出系統對話框）。
  denied,

  /// 使用者拒絕且系統不會再跳出對話框，只能到系統設定開啟。
  permanentlyDenied,

  /// 受家長控制或企業政策限制，使用者無法自行開啟。
  restricted,
}

/// 相機權限的存取介面。
///
/// 畫面只透過這個介面詢問或請求權限，測試以假的實作替換，
/// 確保「先說明用途，使用者按下才請求」可以被驗證。
abstract class CameraPermissionGateway {
  /// 查詢目前狀態，不會跳出系統對話框。
  Future<CameraPermissionStatus> status();

  /// 請求權限，會跳出系統對話框。只能在使用者明確按下按鈕後呼叫。
  Future<CameraPermissionStatus> request();

  /// 開啟本 App 的系統設定頁。回傳是否成功開啟。
  Future<bool> openSettings();
}

/// 以 permission_handler 實作的正式版本。
class PermissionHandlerCameraGateway implements CameraPermissionGateway {
  const PermissionHandlerCameraGateway();

  @override
  Future<CameraPermissionStatus> status() async =>
      _map(await ph.Permission.camera.status);

  @override
  Future<CameraPermissionStatus> request() async =>
      _map(await ph.Permission.camera.request());

  @override
  Future<bool> openSettings() => ph.openAppSettings();

  static CameraPermissionStatus _map(ph.PermissionStatus status) {
    switch (status) {
      case ph.PermissionStatus.granted:
      case ph.PermissionStatus.limited:
      case ph.PermissionStatus.provisional:
        return CameraPermissionStatus.granted;
      case ph.PermissionStatus.denied:
        return CameraPermissionStatus.denied;
      case ph.PermissionStatus.permanentlyDenied:
        return CameraPermissionStatus.permanentlyDenied;
      case ph.PermissionStatus.restricted:
        return CameraPermissionStatus.restricted;
    }
  }
}
