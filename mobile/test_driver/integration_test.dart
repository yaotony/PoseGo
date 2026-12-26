import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// 把 integration test 截的圖存到 docs/screenshots/`<name>`.png（相對 repo 根目錄）。
/// 用法見 integration_test/screenshots_test.dart 檔頭。
Future<void> main() => integrationDriver(
  onScreenshot: (name, bytes, [args]) async {
    final dir = Directory('../docs/screenshots');
    await dir.create(recursive: true);
    await File('${dir.path}/$name.png').writeAsBytes(bytes);
    return true;
  },
);
