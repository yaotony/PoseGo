import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posego/app/app_router.dart';
import 'package:posego/app/posego_app.dart';
import 'package:posego/app/routes.dart';
import 'package:posego/app/screen_keys.dart';
import 'package:posego/core/collection/pose_collection_store.dart';
import 'package:posego/features/favorites/favorites_screen.dart';
import 'package:posego/features/gallery/gallery_screen.dart';
import 'package:posego/features/home/recent_poses_section.dart';
import 'package:posego/features/shell/app_shell.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/widgets/favorite_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';
import 'helpers/phone_viewport.dart';

void main() {
  group('PoseCollectionStore', () {
    test('收藏切換：最新加入的在最前面，再切一次就取消', () {
      final store = InMemoryPoseCollectionStore();
      var notified = 0;
      store.addListener(() => notified++);

      expect(store.toggleFavorite('a'), isTrue);
      expect(store.toggleFavorite('b'), isTrue);
      expect(store.favorites, ['b', 'a']);
      expect(store.isFavorite('a'), isTrue);

      expect(store.toggleFavorite('a'), isFalse);
      expect(store.favorites, ['b']);
      expect(store.isFavorite('a'), isFalse);
      expect(notified, 3);
    });

    test('最近使用：依時間排序、重複開啟只移到最前面、最多 10 筆', () {
      final store = InMemoryPoseCollectionStore();
      for (var i = 0; i < 12; i++) {
        store.recordOpened('p$i');
      }
      expect(store.recents.length, PoseCollectionStore.maxRecents);
      expect(store.recents.first, 'p11');
      expect(store.recents.last, 'p2');

      store.recordOpened('p5');
      expect(store.recents.first, 'p5');
      expect(store.recents.where((s) => s == 'p5'), hasLength(1));
      expect(store.recents.length, 10);
    });

    test('重啟後資料仍在：寫進 shared_preferences，新 store 讀得回來', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final first = SharedPrefsPoseCollectionStore(prefs);
      first.toggleFavorite('beach-look-back');
      first.toggleFavorite('beach-sit-knees');
      first.recordOpened('beach-walk-away');
      first.recordOpened('beach-look-back');

      final reopened = SharedPrefsPoseCollectionStore(prefs);
      expect(reopened.favorites, ['beach-sit-knees', 'beach-look-back']);
      expect(reopened.recents, ['beach-look-back', 'beach-walk-away']);
    });
  });

  group('收藏與最近使用畫面', () {
    late GoRouter router;
    late InMemoryPoseCollectionStore store;

    setUp(() {
      router = createAppRouter(initialLocation: Routes.gallery);
      store = InMemoryPoseCollectionStore();
    });
    tearDown(() => router.dispose());

    Future<void> pumpApp(WidgetTester tester) async {
      useZhTwPhone(tester);
      await tester.pumpWidget(
        PoseGoApp(
          services: fakeServices(poseCollection: store),
          router: router,
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapKey(WidgetTester tester, Key key) async {
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
    }

    const slug = 'beach-look-back';

    testWidgets('圖鑑按收藏，收藏頁出現；詳情頁同步，取消後收藏頁回到空狀態', (tester) async {
      await pumpApp(tester);

      await tapKey(tester, FavoriteKeys.button(slug));
      expect(store.isFavorite(slug), isTrue);

      await tapKey(tester, NavKeys.favorites);
      expect(find.byKey(ScreenKeys.favorites), findsOneWidget);
      expect(find.byKey(FavoritesKeys.pose(slug)), findsOneWidget);
      expect(find.byKey(FavoritesKeys.empty), findsNothing);

      // 進詳情：愛心已是實心，點下去取消。
      await tapKey(tester, FavoritesKeys.pose(slug));
      expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      await tapKey(tester, FavoriteKeys.button(slug));
      expect(store.isFavorite(slug), isFalse);
      expect(find.byIcon(Icons.favorite_outline_rounded), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(FavoritesKeys.pose(slug)), findsNothing);
      expect(find.byKey(FavoritesKeys.empty), findsOneWidget);
    });

    testWidgets('詳情頁加入收藏後，圖鑑上的愛心跟著變實心', (tester) async {
      await pumpApp(tester);
      expect(find.byIcon(Icons.favorite_rounded), findsNothing);

      await tapKey(tester, GalleryKeys.pose(slug));
      await tapKey(tester, FavoriteKeys.button(slug));
      expect(store.favorites, [slug]);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.gallery), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    });

    testWidgets('收藏頁沒有收藏時顯示空狀態，按鈕帶到圖鑑', (tester) async {
      await pumpApp(tester);
      await tapKey(tester, NavKeys.favorites);

      expect(find.byKey(FavoritesKeys.empty), findsOneWidget);
      expect(find.text('還沒有收藏的姿勢'), findsOneWidget);

      await tapKey(tester, FavoritesKeys.browse);
      expect(find.byKey(ScreenKeys.gallery), findsOneWidget);
    });

    testWidgets('開啟過的姿勢出現在首頁「最近看過」，最近的在最左', (tester) async {
      await pumpApp(tester);
      router.go(Routes.home);
      await tester.pumpAndSettle();
      expect(find.byKey(RecentKeys.section), findsNothing);

      router.push(Routes.poseDetail('beach-look-back'));
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();
      router.push(Routes.poseDetail('beach-sit-knees'));
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();

      expect(store.recents, ['beach-sit-knees', 'beach-look-back']);
      expect(find.byKey(RecentKeys.section), findsOneWidget);
      expect(find.text('最近看過'), findsOneWidget);
      final left = tester.getTopLeft(
        find.byKey(RecentKeys.pose('beach-sit-knees')),
      );
      final right = tester.getTopLeft(
        find.byKey(RecentKeys.pose('beach-look-back')),
      );
      expect(left.dx, lessThan(right.dx));

      await tapKey(tester, RecentKeys.pose('beach-look-back'));
      expect(find.byKey(ScreenKeys.poseDetail), findsOneWidget);
      expect(store.recents.first, 'beach-look-back');
    });

    testWidgets('目錄找不到的姿勢不會出現在收藏頁', (tester) async {
      store = InMemoryPoseCollectionStore(favorites: ['gone', slug]);
      await pumpApp(tester);
      await tapKey(tester, NavKeys.favorites);

      expect(find.byKey(FavoritesKeys.pose(slug)), findsOneWidget);
      expect(PoseCatalog.byId('gone'), isNull);
    });
  });
}
