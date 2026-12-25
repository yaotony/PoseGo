import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../camera/camera_service.dart';

/// 拍下的照片在 App 私有目錄裡的存取。
///
/// 相機套件把照片寫在暫存目錄（系統可能隨時清掉），拍完立刻用 [adopt] 搬進私有目錄，
/// 之後的檢視、存進系統相簿、刪除與「清除本機照片」都只透過這個介面。
/// 實作不得上傳照片。
abstract class PhotoStore {
  /// 把剛拍好的照片搬進私有目錄，回傳新的路徑，順序不變。
  /// 沒有檔案的照片（stub）原樣回傳。
  Future<List<CapturedPhoto>> adopt(List<CapturedPhoto> photos);

  /// 刪除一張照片的檔案；檔案已不存在時視為成功。
  Future<void> delete(CapturedPhoto photo);

  /// 私有目錄目前有幾張照片。
  Future<int> count();

  /// 清除私有目錄裡所有照片，回傳清掉幾張。
  Future<int> clearAll();
}

/// 把照片存在 App 私有的 Application Support 目錄（`<support>/photos`）。
///
/// Android 是 App 內部儲存、iOS 是 App 沙盒的 Library/Application Support，
/// 其他 App 與「檔案」App 都讀不到；不是暫存目錄，系統不會因空間不足而清除。
class LocalPhotoStore implements PhotoStore {
  /// [root] 預設為 `getApplicationSupportDirectory()/photos`；測試傳入暫存目錄。
  LocalPhotoStore({Future<Directory> Function()? root})
    : _root = root ?? _defaultRoot;

  final Future<Directory> Function() _root;

  static Future<Directory> _defaultRoot() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}${Platform.pathSeparator}photos');
  }

  Future<Directory> _ensureRoot() async {
    final dir = await _root();
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  @override
  Future<List<CapturedPhoto>> adopt(List<CapturedPhoto> photos) async {
    final result = <CapturedPhoto>[];
    for (final photo in photos) {
      final source = photo.filePath;
      if (source == null) {
        result.add(photo);
        continue;
      }
      final dir = await _ensureRoot();
      final target = File(
        '${dir.path}${Platform.pathSeparator}${_fileName(photo.id, source)}',
      );
      await _move(File(source), target);
      result.add(
        CapturedPhoto(
          id: photo.id,
          capturedAt: photo.capturedAt,
          filePath: target.path,
        ),
      );
    }
    return result;
  }

  /// 先 rename（同一個檔案系統最快）；失敗（暫存與私有目錄在不同磁碟區）改複製後刪來源。
  Future<void> _move(File source, File target) async {
    try {
      await source.rename(target.path);
    } on FileSystemException {
      await source.copy(target.path);
      try {
        await source.delete();
      } on FileSystemException {
        // 暫存檔刪不掉不影響結果，系統會自行清理。
      }
    }
  }

  @override
  Future<void> delete(CapturedPhoto photo) async {
    final path = photo.filePath;
    if (path == null) return;
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<int> count() async {
    final dir = await _root();
    if (!await dir.exists()) return 0;
    return dir.list().where((entity) => entity is File).length;
  }

  @override
  Future<int> clearAll() async {
    final dir = await _root();
    if (!await dir.exists()) return 0;
    var removed = 0;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      await entity.delete();
      removed++;
    }
    return removed;
  }

  static final _unsafeChars = RegExp(r'[^A-Za-z0-9_-]');
  static final _safeExt = RegExp(r'^\.[A-Za-z0-9]{1,5}$');

  /// 檔名只留安全字元，副檔名沿用來源（camera 套件拍出來是 .jpg）。
  static String _fileName(String id, String source) {
    final dot = source.lastIndexOf('.');
    final slash = source.lastIndexOf(Platform.pathSeparator);
    final ext = dot > slash && dot >= 0 ? source.substring(dot) : '.jpg';
    return '${id.replaceAll(_unsafeChars, '_')}${_safeExt.hasMatch(ext) ? ext : '.jpg'}';
  }
}

/// 只在記憶體記帳的 [PhotoStore]，供 app shell 與測試使用，不碰檔案系統。
class InMemoryPhotoStore implements PhotoStore {
  InMemoryPhotoStore({Iterable<CapturedPhoto> initial = const []})
    : _photos = [...initial];

  final List<CapturedPhoto> _photos;

  /// 目前記帳中的照片（唯讀檢視）。
  List<CapturedPhoto> get photos => List.unmodifiable(_photos);

  @override
  Future<List<CapturedPhoto>> adopt(List<CapturedPhoto> photos) async {
    _photos.addAll(photos.where((p) => p.filePath != null));
    return photos;
  }

  @override
  Future<void> delete(CapturedPhoto photo) async {
    _photos.removeWhere((p) => p.id == photo.id);
  }

  @override
  Future<int> count() async => _photos.length;

  @override
  Future<int> clearAll() async {
    final removed = _photos.length;
    _photos.clear();
    return removed;
  }
}
