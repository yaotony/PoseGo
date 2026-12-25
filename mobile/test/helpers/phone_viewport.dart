import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 把測試畫面設成草稿 B 的 390×844（3x）、語系設成 zh-TW，測完還原。
void useZhTwPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.localesTestValue = const [
    Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'TW',
    ),
  ];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
}
