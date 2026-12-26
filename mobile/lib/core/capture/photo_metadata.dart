import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:native_exif/native_exif.dart';

/// 拍照當下的位置（#87）。只寫進照片的 EXIF，不上傳。
@immutable
class PhotoLocation {
  const PhotoLocation({
    required this.latitude,
    required this.longitude,
    this.altitude,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double? altitude;
  final DateTime timestamp;
}

/// 要寫進照片的資訊。相機套件拍出的 JPEG 本來就有相機型號、方向、曝光等欄位，
/// 這裡補拍攝時間、軟體名稱與（有同意時的）GPS。
@immutable
class PhotoMetadata {
  const PhotoMetadata({required this.capturedAt, this.location});

  final DateTime capturedAt;
  final PhotoLocation? location;

  static const software = 'PoseGo';
}

/// 把 [PhotoMetadata] 寫進 JPEG 的 EXIF。寫入失敗不影響拍照，呼叫端會吞掉例外。
abstract class PhotoMetadataWriter {
  Future<void> write(String path, PhotoMetadata metadata);
}

/// 不寫任何東西（stub 與測試預設）。
class NoopPhotoMetadataWriter implements PhotoMetadataWriter {
  const NoopPhotoMetadataWriter();

  @override
  Future<void> write(String path, PhotoMetadata metadata) async {}
}

/// 用 native_exif（iOS ImageIO／Android ExifInterface）寫入；GPS 欄位依 EXIF 2.3。
class NativeExifMetadataWriter implements PhotoMetadataWriter {
  const NativeExifMetadataWriter();

  @override
  Future<void> write(String path, PhotoMetadata metadata) async {
    final exif = await Exif.fromPath(path);
    try {
      final attributes = <String, Object>{
        'Software': PhotoMetadata.software,
        'DateTimeOriginal': _exifDate(metadata.capturedAt.toLocal()),
        ...?_gps(metadata.location),
      };
      await exif.writeAttributes(attributes);
    } finally {
      await exif.close();
    }
  }

  /// EXIF 的時間格式 `YYYY:MM:DD HH:MM:SS`。
  static String _exifDate(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}:${two(t.month)}:${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  /// GPS 欄位；緯度／經度以十進位度數字串寫入（native_exif 會轉成 EXIF 的度分秒）。
  static Map<String, Object>? _gps(PhotoLocation? loc) {
    if (loc == null) return null;
    final utc = loc.timestamp.toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    return {
      'GPSLatitude': loc.latitude.abs().toString(),
      'GPSLatitudeRef': loc.latitude >= 0 ? 'N' : 'S',
      'GPSLongitude': loc.longitude.abs().toString(),
      'GPSLongitudeRef': loc.longitude >= 0 ? 'E' : 'W',
      if (loc.altitude != null) ...{
        'GPSAltitude': loc.altitude!.abs().toString(),
        'GPSAltitudeRef': loc.altitude! >= 0 ? '0' : '1',
      },
      'GPSDateStamp': '${utc.year}:${two(utc.month)}:${two(utc.day)}',
      'GPSTimeStamp': '${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}',
    };
  }
}

/// 取得目前位置。沒有權限、定位關閉或逾時都回傳 null，不會丟例外。
abstract class LocationProvider {
  Future<PhotoLocation?> current({Duration timeout});
}

/// 永遠沒有位置（stub 與測試預設）。
class NoopLocationProvider implements LocationProvider {
  const NoopLocationProvider();

  @override
  Future<PhotoLocation?> current({
    Duration timeout = const Duration(seconds: 2),
  }) async => null;
}

/// 用 geolocator 取得位置；第一次會向系統要「使用 App 期間」的定位權限。
class GeolocatorLocationProvider implements LocationProvider {
  const GeolocatorLocationProvider();

  @override
  Future<PhotoLocation?> current({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: timeout,
        ),
      );
      return PhotoLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        altitude: position.altitude,
        timestamp: position.timestamp,
      );
    } catch (_) {
      return null;
    }
  }
}
