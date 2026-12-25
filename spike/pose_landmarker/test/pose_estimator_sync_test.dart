import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// spike 複製了 mobile 的 PoseEstimator interface（不用 path 依賴，避免把整個 app
/// 的外掛帶進 spike）。這個測試確保複本與 mobile/ 原檔逐字相同；
/// mobile 改了 interface 而 spike 沒跟上時會失敗。
void main() {
  test('lib/core/pose/pose_estimator.dart 與 mobile 原檔一致', () {
    final copy = File('lib/core/pose/pose_estimator.dart');
    final original = File('../../mobile/lib/core/pose/pose_estimator.dart');
    expect(original.existsSync(), isTrue, reason: '找不到 ${original.path}');
    expect(copy.readAsStringSync(), original.readAsStringSync());
  });
}
