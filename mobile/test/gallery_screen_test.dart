import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/features/gallery/gallery_screen.dart';
import 'package:posego/features/home/home_screen.dart';
import 'package:posego/features/pose_detail/pose_detail_screen.dart';
import 'package:posego/features/shell/app_shell.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_filter.dart';
import 'package:posego/shared/poses/pose_sticker.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  late GoRouter router;

  setUp(() => router = createAppRouter(initialLocation: Routes.gallery));
  tearDown(() => router.dispose());

  const keys = GalleryKeys.filterKeys;

  Future<void> pumpGallery(WidgetTester tester) async {
    useZhTwPhone(tester);
    await tester.pumpWidget(
      PoseGoApp(services: fakeServices(), router: router),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapChip(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  /// 把圖鑑篩選清成「全部」。
  Future<void> showAll(WidgetTester tester) async {
    await tapChip(tester, keys.people(null));
    await tapChip(tester, keys.scene(null));
  }

  Finder poseFinder(String slug) =>
      find.byKey(GalleryKeys.pose(slug), skipOffstage: false);

  /// 從頂端捲到底，收集圖鑑裡出現過的姿勢（ListView 只建出畫面附近的項目）。
  Future<Set<String>> collectSlugs(WidgetTester tester) async {
    final scrollable = find
        .descendant(
          of: find.byKey(GalleryKeys.list),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(0);
    await tester.pump();
    final slugs = <String>{};
    while (true) {
      slugs.addAll(
        tester
            .widgetList<PoseSticker>(
              find.byType(PoseSticker, skipOffstage: false),
            )
            .map((w) => w.pose.slug),
      );
      if (position.pixels >= position.maxScrollExtent) break;
      position.jumpTo(
        math.min(position.pixels + 300, position.maxScrollExtent),
      );
      await tester.pump();
    }
    // 捲回頂端，讓後續操作找得到列表上方的搜尋框與篩選列。
    position.jumpTo(0);
    await tester.pump();
    return slugs;
  }

  testWidgets('圖鑑顯示人數、場景、難度三列篩選，預設沿用首頁的 1 人・女生＋海邊', (tester) async {
    await pumpGallery(tester);

    expect(find.byKey(ScreenKeys.gallery), findsOneWidget);
    expect(find.text('姿勢圖鑑'), findsOneWidget);
    for (final label in ['1 人・女生', '1 人・男生', '2 人', '3 人以上', '不限難度']) {
      expect(find.text(label), findsOneWidget, reason: '缺少 chip：$label');
    }
    expect(find.byKey(GalleryKeys.section(PoseScene.beach)), findsOneWidget);
    expect(poseFinder('beach-look-back'), findsOneWidget);
    expect(poseFinder('beach-sit-knees'), findsOneWidget);
    expect(poseFinder('beach-walk-away'), findsNothing);
    // 只有一個場景時直接全部顯示，沒有展開鈕。
    expect(
      find.descendant(
        of: find.byKey(GalleryKeys.section(PoseScene.beach)),
        matching: find.byType(PoseSticker, skipOffstage: false),
      ),
      findsNWidgets(20),
    );
    expect(
      find.byKey(GalleryKeys.toggle(PoseScene.beach), skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('全部篩選清掉後，每個場景各先顯示 4 式，旁邊標示全部式數（手勢 16、其他 50）', (tester) async {
    await pumpGallery(tester);
    await showAll(tester);

    final slugs = await collectSlugs(tester);
    expect(slugs, {
      for (final scene in PoseScene.values)
        ...PoseFilter.preview(
          PoseCatalog.all.where((p) => p.scene == scene).toList(),
        ).map((p) => p.slug),
    });
    expect(slugs, hasLength(36));
    final scrollable = find
        .descendant(
          of: find.byKey(GalleryKeys.list),
          matching: find.byType(Scrollable),
        )
        .first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pump();
    for (final scene in PoseScene.values) {
      final section = find.byKey(GalleryKeys.section(scene));
      await tester.scrollUntilVisible(section, 300, scrollable: scrollable);
      expect(
        find.descendant(
          of: section,
          matching: find.byType(PoseSticker, skipOffstage: false),
        ),
        findsNWidgets(4),
        reason: '$scene 收合時應有 4 式',
      );
      expect(
        find.descendant(
          of: section,
          matching: find.text(
            scene == PoseScene.gesture ? '看全部 16 式' : '看全部 50 式',
          ),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('按「看全部」展開該場景 50 式，再按「收合」回到 4 式', (tester) async {
    await pumpGallery(tester);
    await showAll(tester);

    final section = find.byKey(GalleryKeys.section(PoseScene.beach));
    Finder stickers() => find.descendant(
      of: section,
      matching: find.byType(PoseSticker, skipOffstage: false),
    );
    await tapChip(tester, GalleryKeys.toggle(PoseScene.beach));
    expect(stickers(), findsNWidgets(50));
    expect(find.text('收合'), findsOneWidget);

    await tapChip(tester, GalleryKeys.toggle(PoseScene.beach));
    expect(stickers(), findsNWidgets(4));
  });

  testWidgets('全部場景展開後，416 式都在圖鑑裡', (tester) async {
    await pumpGallery(tester);
    await showAll(tester);
    final scrollable = find
        .descendant(
          of: find.byKey(GalleryKeys.list),
          matching: find.byType(Scrollable),
        )
        .first;
    for (final scene in PoseScene.values) {
      // ListView 只建出畫面附近的項目，先捲到該場景的展開鈕。
      final toggle = find.byKey(GalleryKeys.toggle(scene));
      await tester.scrollUntilVisible(toggle, 300, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
    }

    final slugs = await collectSlugs(tester);
    expect(slugs, PoseCatalog.all.map((p) => p.slug).toSet());
  });

  testWidgets('切到 1 人・男生後每個場景只剩男生，收合時各 4 式', (tester) async {
    await pumpGallery(tester);
    await showAll(tester);
    await tapChip(tester, keys.people(PeopleFilter.soloMale));

    final slugs = await collectSlugs(tester);
    expect(slugs, hasLength(32));
    final male = PoseCatalog.all.where((p) => p.gender == PoseGender.male);
    expect(male.map((p) => p.slug).toSet().containsAll(slugs), isTrue);
    expect(find.text('看全部 20 式', skipOffstage: false), findsWidgets);
  });

  testWidgets('難度篩選只留該難度', (tester) async {
    await pumpGallery(tester);
    await showAll(tester);
    await tapChip(tester, keys.scene(PoseScene.city));
    await tapChip(tester, keys.difficulty(PoseDifficulty.mid));

    final slugs = await collectSlugs(tester);
    expect(
      slugs,
      PoseCatalog.all
          .where(
            (p) =>
                p.scene == PoseScene.city && p.difficulty == PoseDifficulty.mid,
          )
          .map((p) => p.slug)
          .toSet(),
    );
  });

  testWidgets('選 2 人顯示 2 人姿勢與示範照，3 人以上同理，切回 1 人後恢復', (tester) async {
    await pumpGallery(tester);
    await tapChip(tester, keys.people(PeopleFilter.duo));

    expect(find.byKey(GalleryKeys.empty), findsNothing);
    expect(poseFinder('beach-duo-hand-walk'), findsOneWidget);
    expect(poseFinder('beach-look-back'), findsNothing);

    await tapChip(tester, keys.people(PeopleFilter.group));
    expect(find.byKey(GalleryKeys.empty), findsNothing);
    expect(poseFinder('beach-group-jump-line'), findsOneWidget);
    expect(poseFinder('beach-duo-hand-walk'), findsNothing);

    await tapChip(tester, keys.people(PeopleFilter.soloFemale));
    expect(poseFinder('beach-look-back'), findsOneWidget);
    expect(poseFinder('beach-group-jump-line'), findsNothing);
  });

  testWidgets('點貼紙開啟詳情', (tester) async {
    await pumpGallery(tester);
    await tester.ensureVisible(find.byKey(GalleryKeys.pose('beach-sit-knees')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(GalleryKeys.pose('beach-sit-knees')));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(PoseDetailKeys.name)).data, '海邊抱膝');
  });

  testWidgets('圖鑑改篩選後回到首頁，首頁跟著變', (tester) async {
    await pumpGallery(tester);
    await tapChip(tester, keys.people(PeopleFilter.soloMale));
    await tapChip(tester, keys.scene(PoseScene.mountain));

    await tester.tap(find.byKey(NavKeys.home));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.home), findsOneWidget);
    expect(find.text('山 · 男生 20 式'), findsOneWidget);
    expect(find.byKey(HomeKeys.pose('mountain-point-far')), findsOneWidget);
  });

  group('搜尋與風格、相機角度篩選', () {
    Future<void> search(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(keys.search), text);
      await tester.pumpAndSettle();
    }

    Set<String> slugsWhere(bool Function(Pose) test) =>
        PoseCatalog.all.where(test).map((p) => p.slug).toSet();

    testWidgets('圖鑑有搜尋框，以及風格、相機角度兩列 chip', (tester) async {
      await pumpGallery(tester);

      expect(find.byKey(keys.search), findsOneWidget);
      for (final label in [
        '全部風格',
        '自然',
        '浪漫',
        '朋友',
        '家庭',
        '俏皮',
        '雜誌感',
        '不限角度',
        '平視',
        '低角度',
        '高角度',
      ]) {
        expect(find.text(label), findsOneWidget, reason: '缺少 chip：$label');
      }
    });

    testWidgets('搜尋即時過濾姿勢名，清除後恢復', (tester) async {
      await pumpGallery(tester);
      await showAll(tester);

      await search(tester, '回眸');
      final found = await collectSlugs(tester);
      expect(found, contains('beach-look-back'));
      expect(found, isNot(contains('cafe-cup-window')));
      expect(found.length, lessThan(32));

      await tester.tap(find.byKey(keys.searchClear));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byKey(keys.search)).controller!.text,
        isEmpty,
      );
      expect(await collectSlugs(tester), hasLength(36));
    });

    testWidgets('搜尋比對說明文字，英文也能搜', (tester) async {
      await pumpGallery(tester);
      await showAll(tester);

      await search(tester, '滑板');
      expect(await collectSlugs(tester), contains('other-skateboard'));

      await search(tester, 'SKATEBOARD');
      expect(await collectSlugs(tester), contains('other-skateboard'));
    });

    testWidgets('搜尋沒有結果時顯示空狀態，清除篩選連搜尋文字一起清掉', (tester) async {
      await pumpGallery(tester);
      await search(tester, 'zzzz不存在');

      expect(find.byKey(GalleryKeys.empty), findsOneWidget);
      await tester.tap(find.byKey(GalleryKeys.clearFilters));
      await tester.pumpAndSettle();
      expect(find.byKey(GalleryKeys.empty), findsNothing);
      expect(
        tester.widget<TextField>(find.byKey(keys.search)).controller!.text,
        isEmpty,
      );
      expect(poseFinder('beach-look-back'), findsOneWidget);
    });

    testWidgets('風格篩選只留該風格', (tester) async {
      await pumpGallery(tester);
      await showAll(tester);
      // 只選一個場景時整組展開，才看得到全部符合的姿勢。
      await tapChip(tester, keys.scene(PoseScene.beach));
      await tapChip(tester, keys.style(PoseStyle.romantic));

      expect(
        await collectSlugs(tester),
        slugsWhere(
          (p) => p.scene == PoseScene.beach && p.style == PoseStyle.romantic,
        ),
      );
    });

    testWidgets('相機角度篩選只留該角度', (tester) async {
      await pumpGallery(tester);
      await showAll(tester);
      // 只選一個場景時整組展開，才看得到全部符合的姿勢。
      await tapChip(tester, keys.scene(PoseScene.beach));
      await tapChip(tester, keys.cameraAngle(CameraAngle.lowAngle));

      expect(
        await collectSlugs(tester),
        slugsWhere(
          (p) =>
              p.scene == PoseScene.beach &&
              p.cameraAngle == CameraAngle.lowAngle,
        ),
      );
    });

    testWidgets('風格、角度、搜尋、場景、性別、難度可以組合', (tester) async {
      await pumpGallery(tester);
      await showAll(tester);
      await tapChip(tester, keys.people(PeopleFilter.soloMale));
      await tapChip(tester, keys.difficulty(PoseDifficulty.mid));
      await tapChip(tester, keys.style(PoseStyle.editorial));
      await tapChip(tester, keys.cameraAngle(CameraAngle.lowAngle));

      final combo = slugsWhere(
        (p) =>
            p.gender == PoseGender.male &&
            p.difficulty == PoseDifficulty.mid &&
            p.style == PoseStyle.editorial &&
            p.cameraAngle == CameraAngle.lowAngle,
      );
      expect(combo, contains('other-sunset-silhouette'));
      expect(await collectSlugs(tester), combo);

      await tapChip(tester, keys.scene(PoseScene.beach));
      expect(find.byKey(GalleryKeys.empty), findsOneWidget);

      await tapChip(tester, keys.scene(PoseScene.other));
      await search(tester, '夕陽');
      expect(await collectSlugs(tester), {'other-sunset-silhouette'});
      await search(tester, '滑板');
      expect(find.byKey(GalleryKeys.empty), findsOneWidget);
    });
  });
}
