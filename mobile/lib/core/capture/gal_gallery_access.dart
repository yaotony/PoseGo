import 'package:gal/gal.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import 'gallery_access.dart';

/// 以 pub.dev 的 `gal` 套件實作的 [GalleryAccess]。
///
/// 只請求「新增照片」權限（iOS `NSPhotoLibraryAddUsageDescription`；Android 10 以上
/// 走 MediaStore 不需權限，Android 9 以下才用 WRITE_EXTERNAL_STORAGE）。
class GalGalleryAccess implements GalleryAccess {
  const GalGalleryAccess();

  @override
  Future<bool> hasAccess() => Gal.hasPermission();

  @override
  Future<bool> requestAccess() => Gal.requestPermission();

  @override
  Future<void> save(String path) async {
    try {
      await Gal.putImage(path);
    } on GalException catch (e) {
      throw GallerySaveException(switch (e.type) {
        GalExceptionType.permissionDenied => GallerySaveFailure.denied,
        GalExceptionType.notEnoughSpace => GallerySaveFailure.noSpace,
        _ => GallerySaveFailure.unknown,
      });
    }
  }

  @override
  Future<bool> openSettings() => ph.openAppSettings();
}
