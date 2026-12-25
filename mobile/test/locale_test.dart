import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/app/posego_app.dart';

import 'helpers/fakes.dart';

void main() {
  Future<void> pumpWithLocales(
    WidgetTester tester,
    List<Locale> locales,
  ) async {
    tester.platformDispatcher.localesTestValue = locales;
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(PoseGoApp(services: fakeServices()));
    await tester.pumpAndSettle();
  }

  testWidgets('裝置語系不支援時預設顯示繁體中文', (tester) async {
    await pumpWithLocales(tester, const [Locale('ja', 'JP')]);
    expect(find.text('今天去哪裡？'), findsOneWidget);
    expect(find.text('首頁'), findsOneWidget);
  });

  testWidgets('裝置語系為 zh-TW 時顯示繁體中文', (tester) async {
    await pumpWithLocales(tester, const [
      Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hant',
        countryCode: 'TW',
      ),
    ]);
    expect(find.text('今天去哪裡？'), findsOneWidget);
  });

  testWidgets('裝置語系為英文時顯示英文', (tester) async {
    await pumpWithLocales(tester, const [Locale('en', 'US')]);
    expect(find.text('Where are you going today?'), findsOneWidget);
  });
}
