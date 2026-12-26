import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// 隱私政策網址。
///
/// 預設指向 repo 的 `docs/DATA_PRIVACY_SECURITY.md`；正式網址確定後以
/// `--dart-define=POSEGO_PRIVACY_POLICY_URL=<網址>` 帶入，不必改程式。
const privacyPolicyUrl = String.fromEnvironment(
  'POSEGO_PRIVACY_POLICY_URL',
  defaultValue: 'https://github.com/yaotony/PoseGo/blob/main/docs/DATA_PRIVACY_SECURITY.md',
);

/// 使用者條款網址。條款頁確定後以 `--dart-define=POSEGO_TERMS_URL=<網址>` 帶入。
const termsUrl = String.fromEnvironment(
  'POSEGO_TERMS_URL',
  defaultValue:
      'https://github.com/yaotony/PoseGo/blob/main/docs/TERMS_OF_SERVICE.md',
);

/// 開啟外部網址。測試注入假的實作，避免真的叫起瀏覽器。
typedef UrlOpener = Future<bool> Function(Uri url);

/// 用系統瀏覽器開啟網址；失敗回傳 false。
Future<bool> openExternalUrl(Uri url) async {
  try {
    return await launchUrl(url, mode: LaunchMode.externalApplication);
  } on Object {
    return false;
  }
}

/// 送給 API 的版本代碼，例如 `0.1.0+1`（同 pubspec 的 version 格式）；讀不到時回傳 null。
Future<String?> loadAppVersionCode() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return info.buildNumber.isEmpty
        ? info.version
        : '${info.version}+${info.buildNumber}';
  } on Object {
    return null;
  }
}

/// 版本字串，例如 `0.1.0 (1)`；讀不到時回傳 null。
Future<String?> loadAppVersionLabel() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return info.buildNumber.isEmpty
        ? info.version
        : '${info.version} (${info.buildNumber})';
  } on Object {
    return null;
  }
}
