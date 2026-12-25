import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/features/home/home_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_filter.dart';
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

  const keys = HomeKeys.filterKeys;

  FilterChip chipOf(WidgetTester tester, Key key) => tester.widget(
    find.descendant(of: find.byKey(key), matching: find.byType(FilterChip)),
  );

  Future<void> tapChip(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  testWidgets('首頁顯示 logo、大標、人數與場景篩選、四張姿勢貼紙', (tester) async {
    await pumpHome(tester);

    expect(find.byKey(ScreenKeys.home), findsOneWidget);
    expect(find.text('今天去哪裡？'), findsOneWidget);
    expect(find.text('撕一張姿勢貼紙'), findsOneWidget);
    expect(find.byKey(HomeKeys.search), findsOneWidget);

    for (final label in ['不限人數', '1 人・女生', '1 人・男生', '2 人', '3 人以上']) {
      expect(find.text(label), findsOneWidget, reason: '缺少人數 chip：$label');
    }
    for (final scene in PoseScene.values) {
      expect(find.byKey(keys.scene(scene)), findsOneWidget);
    }
    // 首頁沒有難度列。
    expect(find.byKey(keys.difficulty(null)), findsNothing);

    // 預設 1 人・女生＋海邊：女生 2 式在前、男生 2 式在後。
    for (final name in ['海邊回眸', '海邊抱膝', '海邊背影走', '海邊蹲看鏡頭']) {
      expect(find.text(name), findsOneWidget, reason: '缺少姿勢貼紙：$name');
    }
    expect(find.text('BEGINNER · 女生'), findsNWidgets(2));
    expect(find.text('BEGINNER · 男生'), findsOneWidget);
    expect(find.text('MID · 男生'), findsOneWidget);
    expect(find.text('海邊 · 女生 2 式＋男生 2 式'), findsOneWidget);
    expect(find.textContaining('AI 合成'), findsOneWidget);

    for (final slug in [
      'beach-look-back',
      'beach-sit-knees',
      'beach-walk-away',
      'beach-squat-look',
    ]) {
      expect(
        find.descendant(
          of: find.byKey(HomeKeys.pose(slug)),
          matching: find.byType(StickerCard),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('預設選取 1 人・女生與海邊；切到男生後男生姿勢排前面', (tester) async {
    await pumpHome(tester);

    expect(chipOf(tester, keys.people(PeopleFilter.soloFemale)).selected, true);
    expect(chipOf(tester, keys.scene(PoseScene.beach)).selected, isTrue);
    expect(chipOf(tester, keys.people(PeopleFilter.soloMale)).selected, false);

    await tapChip(tester, keys.people(PeopleFilter.soloMale));
    expect(chipOf(tester, keys.people(PeopleFilter.soloMale)).selected, true);
    expect(
      chipOf(tester, keys.people(PeopleFilter.soloFemale)).selected,
      false,
    );
    expect(find.text('海邊 · 男生 2 式＋女生 2 式'), findsOneWidget);

    // 第一列（上面）是男生的兩張。
    final walkAway = tester.getTopLeft(
      find.byKey(HomeKeys.pose('beach-walk-away')),
    );
    final lookBack = tester.getTopLeft(
      find.byKey(HomeKeys.pose('beach-look-back')),
    );
    expect(walkAway.dy, lessThan(lookBack.dy));
  });

  testWidgets('切換場景後顯示該場景的 4 式', (tester) async {
    await pumpHome(tester);

    await tapChip(tester, keys.scene(PoseScene.cafe));
    for (final name in ['撥髮側站', '窗邊捧杯', '托腮看書', '門邊倚靠']) {
      expect(find.text(name), findsOneWidget, reason: '缺少姿勢貼紙：$name');
    }
    expect(find.text('海邊回眸'), findsNothing);
  });

  testWidgets('選 2 人時顯示多人姿勢準備中的空狀態', (tester) async {
    await pumpHome(tester);

    await tapChip(tester, keys.people(PeopleFilter.duo));
    expect(find.byKey(HomeKeys.empty), findsOneWidget);
    expect(find.text('多人姿勢準備中'), findsOneWidget);
    expect(find.byKey(HomeKeys.pose('beach-look-back')), findsNothing);
  });

  testWidgets('點姿勢貼紙進入該姿勢的詳情', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(HomeKeys.pose('beach-walk-away')));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data, '海邊背影走');
  });
}
