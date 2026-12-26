import 'dart:convert' show Utf8Decoder;
import 'dart:io' show gzip;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Flutter 不會自動收進授權頁、但必須隨 App 散布的第三方授權與聲明。
///
/// 檔案由 `tool/update_third_party_notices.sh` 從鎖定版本的套件複製；
/// 各套件自己的 LICENSE 由 Flutter 自動收錄，不在這裡。
abstract final class ThirdPartyNotices {
  static const mediaPipeNotice = 'assets/licenses/mediapipe_NOTICE.gz';
  static const openCvCaroteneNotices =
      'assets/licenses/opencv_carotene_NOTICES.txt';
  static const poseModelLicense =
      'assets/licenses/pose_landmarker_model_LICENSE.txt';

  /// 授權頁上 MediaPipe 相關條目使用的名稱。
  static const mediaPipePackages = ['MediaPipe Tasks (Google)'];
  static const poseModelPackages = ['MediaPipe Pose Landmarker lite model'];

  static bool _registered = false;

  /// 在 `runApp` 前呼叫一次；內容在開啟授權頁時才讀取。
  static void register({AssetBundle? bundle}) {
    if (_registered) return;
    _registered = true;
    LicenseRegistry.addLicense(() => entries(bundle ?? rootBundle));
  }

  /// 依序產生 MediaPipe NOTICE（含 MediaPipe Tasks 隱私聲明）、OpenCV carotene
  /// notices 與姿勢模型授權。
  static Stream<LicenseEntry> entries(AssetBundle bundle) async* {
    final notice = await bundle.load(mediaPipeNotice);
    yield LicenseEntryWithLineBreaks(
      mediaPipePackages,
      await compute(
        _gunzipUtf8,
        notice.buffer.asUint8List(notice.offsetInBytes, notice.lengthInBytes),
      ),
    );
    yield LicenseEntryWithLineBreaks(
      mediaPipePackages,
      await bundle.loadString(openCvCaroteneNotices),
    );
    yield LicenseEntryWithLineBreaks(
      poseModelPackages,
      await bundle.loadString(poseModelLicense),
    );
  }
}

/// 解壓並以 UTF-8 解碼（容許錯誤位元組，避免單一字元毀掉整份聲明）。
String _gunzipUtf8(Uint8List bytes) =>
    const Utf8Decoder(allowMalformed: true).convert(gzip.decode(bytes));
