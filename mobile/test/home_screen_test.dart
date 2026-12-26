import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/features/gallery/gallery_screen.dart';
import 'package:posego/features/home/home_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_filter.dart';
import 'package:posego/shared/poses/pose_sticker.dart';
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
    // 手勢場景（#103）的 chip 在最後。
    expect(
      find.descendant(
        of: find.byKey(keys.scene(PoseScene.gesture)),
        matching: find.text('手勢'),
      ),
      findsOneWidget,
    );
    // 首頁沒有難度列。
    expect(find.byKey(keys.difficulty(null)), findsNothing);

    // 預設 1 人・女生＋海邊：女生的前 4 式，說明寫全部 20 式。
    for (final name in ['海邊回眸', '海邊抱膝', '提裙踏浪', '壓帽望海']) {
      expect(find.text(name), findsOneWidget, reason: '缺少姿勢貼紙：$name');
    }
    expect(find.text('海邊背影走'), findsNothing);
    expect(find.text('海邊蹲看鏡頭'), findsNothing);
    expect(find.text('BEGINNER · 女生'), findsNWidgets(4));
    expect(find.textContaining('· 男生'), findsNothing);
    expect(find.text('海邊 · 女生 20 式'), findsOneWidget);
    // 合成標示在貼紙堆與「看全部」下方，ListView 要捲過去才會建出來。
    await tester.scrollUntilVisible(
      find.textContaining('AI 合成'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('AI 合成'), findsOneWidget);

    for (final slug in ['beach-look-back', 'beach-sit-knees']) {
      expect(
        find.descendant(
          of: find.byKey(HomeKeys.pose(slug)),
          matching: find.byType(StickerCard),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('預設選取 1 人・女生與海邊；切到男生後只剩男生姿勢', (tester) async {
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
    expect(find.text('海邊 · 男生 20 式'), findsOneWidget);

    // 只剩男生的兩張，女生的不再出現。
    expect(find.byKey(HomeKeys.pose('beach-walk-away')), findsOneWidget);
    expect(find.byKey(HomeKeys.pose('beach-squat-look')), findsOneWidget);
    expect(find.byKey(HomeKeys.pose('beach-look-back')), findsNothing);
    expect(find.byKey(HomeKeys.pose('beach-sit-knees')), findsNothing);
  });

  testWidgets('切換場景後顯示該場景所選性別的姿勢', (tester) async {
    await pumpHome(tester);

    await tapChip(tester, keys.scene(PoseScene.cafe));
    for (final name in ['撥髮側站', '窗邊捧杯', '翻看菜單', '吧台倚靠']) {
      expect(find.text(name), findsOneWidget, reason: '缺少姿勢貼紙：$name');
    }
    expect(find.text('托腮看書'), findsNothing);
    expect(find.text('海邊回眸'), findsNothing);
  });

  testWidgets('選 2 人時顯示該場景的 2 人姿勢，不再是空狀態', (tester) async {
    await pumpHome(tester);

    await tapChip(tester, keys.people(PeopleFilter.duo));
    expect(find.byKey(HomeKeys.empty), findsNothing);
    expect(find.text('海邊 · 2 人 6 式'), findsOneWidget);
    expect(find.byKey(HomeKeys.pose('beach-duo-hand-walk')), findsOneWidget);
    expect(find.byKey(HomeKeys.pose('beach-look-back')), findsNothing);

    await tapChip(tester, keys.people(PeopleFilter.group));
    expect(find.byKey(HomeKeys.empty), findsNothing);
    expect(find.byKey(HomeKeys.pose('beach-group-jump-line')), findsOneWidget);
  });

  testWidgets('點姿勢貼紙進入該姿勢的詳情', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(HomeKeys.pose('beach-sit-knees')));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data, '海邊抱膝');
  });

  testWidgets('「看全部 20 式」清掉難度後進圖鑑，顯示該場景該性別全部 20 式', (tester) async {
    await pumpHome(tester);

    // 首頁有篩選列等多個可捲動元件，指定主清單（第一個 Scrollable）往下捲。
    await tester.scrollUntilVisible(
      find.byKey(HomeKeys.seeAll),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(ScreenKeys.home),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.byKey(HomeKeys.seeAll));
    await tester.pumpAndSettle();
    expect(find.text('看全部 20 式'), findsOneWidget);
    await tester.tap(find.byKey(HomeKeys.seeAll));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.gallery), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(GalleryKeys.section(PoseScene.beach)),
        matching: find.byType(PoseSticker, skipOffstage: false),
      ),
      findsNWidgets(20),
    );
  });

  testWidgets('選 2 人時「看全部 6 式」進圖鑑，只看到該場景的 2 人姿勢', (tester) async {
    await pumpHome(tester);

    await tapChip(tester, keys.people(PeopleFilter.duo));
    await tester.scrollUntilVisible(
      find.byKey(HomeKeys.seeAll),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(ScreenKeys.home),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('看全部 6 式'), findsOneWidget);
  });
}
