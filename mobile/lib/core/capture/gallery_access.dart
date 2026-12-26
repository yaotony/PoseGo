/// 存進系統相簿失敗的原因。
enum GallerySaveFailure {
  /// 沒有權限（被拒絕）。
  denied,

  /// 裝置儲存空間不足。
  noSpace,

  /// 其他錯誤（格式不支援、平台錯誤）。
  unknown,
}

/// 存進系統相簿失敗。
class GallerySaveException implements Exception {
  const GallerySaveException(this.reason);

  final GallerySaveFailure reason;

  @override
  String toString() => 'GallerySaveException: ${reason.name}';
}

/// 把照片「新增」到系統相簿的介面。
///
/// 只新增、不讀取相簿，也不會上傳；使用者按下存檔才會呼叫。
abstract class GalleryAccess {
  /// 目前是否已有新增照片到相簿的權限，不會跳出系統對話框。
  Future<bool> hasAccess();

  /// 向系統請求權限；已被永久拒絕時直接回傳 false，不會再跳對話框。
  Future<bool> requestAccess();

  /// 把 [path] 的照片存進相簿。失敗時丟出 [GallerySaveException]。
  Future<void> save(String path);

  /// 開啟系統的 App 設定頁，讓使用者在被拒絕後手動開啟權限。
  Future<bool> openSettings();
}

/// 不接任何平台的 stub：權限由 [granted] 決定、存檔記帳，供 app shell 與測試使用。
class StubGalleryAccess implements GalleryAccess {
  StubGalleryAccess({this.granted = true});

  /// [hasAccess] 與 [requestAccess] 的結果。
  bool granted;

  /// 已存進相簿的路徑。
  final List<String> saved = [];

  int requestCalls = 0;
  int openSettingsCalls = 0;

  @override
  Future<bool> hasAccess() async => granted;

  @override
  Future<bool> requestAccess() async {
    requestCalls++;
    return granted;
  }

  @override
  Future<void> save(String path) async {
    if (!granted) throw const GallerySaveException(GallerySaveFailure.denied);
    saved.add(path);
  }

  @override
  Future<bool> openSettings() async {
    openSettingsCalls++;
    return true;
  }
}
