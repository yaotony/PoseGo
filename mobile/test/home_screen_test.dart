import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/features/home/home_filters.dart';
import 'package:posego/features/home/home_screen.dart';
import 'package:posego/shared/demo/demo_poses.dart';
import 'package:posego/shared/widgets/sticker_card.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;

  setUp(() => router = createAppRouter());
  tearDown(() => router.dispose());

  Future<void> pumpHome(WidgetTester tester) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(services: fakeServices(), router: router),
    );
    await tester.pumpAndSettle();
  }

  FilterChip chipOf(WidgetTester tester, HomeFilter filter) => tester.widget(
    find.descendant(
      of: find.byKey(HomeKeys.filter(filter)),
      matching: find.byType(FilterChip),
    ),
  );

  testWidgets('首頁顯示 logo、大標、篩選 chip 與四張姿勢貼紙', (tester) async {
    await pumpHome(tester);

    expect(find.byKey(ScreenKeys.home), findsOneWidget);
    expect(find.text('今天去哪裡？'), findsOneWidget);
    expect(find.text('撕一張姿勢貼紙'), findsOneWidget);
    expect(find.byKey(HomeKeys.search), findsOneWidget);

    for (final label in ['1 人', '海邊', '自然', '初學者', '腳架友善']) {
      expect(find.text(label), findsOneWidget, reason: '缺少篩選 chip：$label');
    }

    for (final name in ['海邊回眸', '靠牆張手', '街頭回頭走', '撥髮側站']) {
      expect(find.text(name), findsOneWidget, reason: '缺少姿勢貼紙：$name');
    }
    expect(find.text('BEGINNER · 1P'), findsNWidgets(3));
    expect(find.text('MID · 1P'), findsOneWidget);
    expect(find.textContaining('AI 合成'), findsOneWidget);

    // 每張姿勢卡都是貼紙材質。
    for (final pose in DemoPoses.all) {
      expect(
        find.descendant(
          of: find.byKey(HomeKeys.pose(pose.id)),
          matching: find.byType(StickerCard),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('預設選取 1 人、海邊、自然，點 chip 會切換選取狀態', (tester) async {
    await pumpHome(tester);

    expect(chipOf(tester, HomeFilter.onePerson).selected, isTrue);
    expect(chipOf(tester, HomeFilter.beach).selected, isTrue);
    expect(chipOf(tester, HomeFilter.natural).selected, isTrue);
    expect(chipOf(tester, HomeFilter.beginner).selected, isFalse);
    expect(chipOf(tester, HomeFilter.tripodFriendly).selected, isFalse);

    await tester.tap(find.text('初學者'));
    await tester.pumpAndSettle();
    expect(chipOf(tester, HomeFilter.beginner).selected, isTrue);

    await tester.tap(find.text('海邊'));
    await tester.pumpAndSettle();
    expect(chipOf(tester, HomeFilter.beach).selected, isFalse);
  });

  testWidgets('點姿勢貼紙進入該姿勢的詳情', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(HomeKeys.pose(DemoPoses.wallArmsUpId)));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    expect(find.textContaining(DemoPoses.wallArmsUpId), findsOneWidget);
  });
}
