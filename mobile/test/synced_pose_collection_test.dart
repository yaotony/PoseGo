import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/api/posego_api_client.dart';
import 'package:posego/core/auth/auth_session.dart';
import 'package:posego/core/collection/pose_collection_store.dart';
import 'package:posego/core/collection/synced_pose_collection_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_api_client.dart';

void main() {
  late FakeApiClient client;
  late InMemoryAuthSession auth;
  late SharedPreferences prefs;

  final t0 = DateTime.utc(2026, 12, 1);
  final t1 = DateTime.utc(2026, 12, 2);
  final t2 = DateTime.utc(2026, 12, 3);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    client = FakeApiClient();
    auth = InMemoryAuthSession();
    client.now = () => t0;
  });

  SyncedPoseCollectionStore makeStore({
    Iterable<String> favorites = const [],
    SharedPreferences? withPrefs,
  }) => SyncedPoseCollectionStore(
    local: InMemoryPoseCollectionStore(favorites: favorites),
    client: client,
    auth: auth,
    prefs: withPrefs ?? prefs,
  );

  /// 讓 unawaited 的同步跑完。
  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  group('未登入', () {
    test('只用本機，完全不呼叫 API', () async {
      final store = makeStore();
      store.toggleFavorite('a');
      store.toggleFavorite('b');
      store.toggleFavorite('a');
      await settle();

      expect(store.favorites, ['b']);
      expect(client.calls, isEmpty);
      expect(await store.syncNow(), isFalse);
      expect(client.calls, isEmpty);
    });
  });

  group('登入後合併', () {
    test('登入前的本機收藏與伺服器收藏取聯集，雙邊都補齊', () async {
      client.serverFavorites.addAll({'b': t0, 'c': t1});
      final store = makeStore(favorites: ['a', 'b']);

      auth.signIn('fake-token');
      await settle();

      expect(store.favorites.toSet(), {'a', 'b', 'c'});
      // 伺服器新增的 c 放最前面，本機原有的順序不變。
      expect(store.favorites, ['c', 'a', 'b']);
      expect(client.serverFavorites.keys.toSet(), {'a', 'b', 'c'});
      expect(client.calls.where((c) => c.startsWith('add:')), ['add:a']);
      expect(client.calls.where((c) => c.startsWith('remove:')), isEmpty);
    });

    test('登入後切換收藏會即時同步到伺服器', () async {
      final store = makeStore();
      auth.signIn('fake-token');
      await settle();

      store.toggleFavorite('a');
      await settle();
      expect(client.serverFavorites.keys, ['a']);

      store.toggleFavorite('a');
      await settle();
      expect(client.serverFavorites, isEmpty);
      expect(store.favorites, isEmpty);
    });

    test('別的裝置移除的收藏，下次同步時本機也移除', () async {
      final store = makeStore();
      auth.signIn('fake-token');
      store.toggleFavorite('a');
      store.toggleFavorite('b');
      await settle();
      expect(client.serverFavorites.keys.toSet(), {'a', 'b'});

      client.serverFavorites.remove('a'); // 別的裝置移除
      await store.syncNow();

      expect(store.favorites, ['b']);
      // 沒有把已被移除的 a 重新上傳。
      expect(client.serverFavorites.keys, ['b']);
    });

    test('登出再登入視同新裝置：伺服器的收藏拉回本機，不會誤刪任何一邊', () async {
      client.serverFavorites['a'] = t0;
      final store = makeStore();
      auth.signIn('fake-token');
      await settle();
      expect(store.favorites, ['a']);

      auth.signOut();
      await settle();
      store.toggleFavorite('a'); // 未登入時取消：只改本機
      expect(store.favorites, isEmpty);

      auth.signIn('fake-token');
      await settle();
      // 登出時清掉了同步狀態，沒有「曾經同步過」的依據可以判定這是刪除。
      expect(store.favorites, ['a']);
      expect(client.serverFavorites.keys, ['a']);
    });
  });

  group('衝突：以伺服器時間較新者為準', () {
    Future<SyncedPoseCollectionStore> syncedWithA() async {
      final store = makeStore();
      auth.signIn('fake-token');
      store.toggleFavorite('a'); // 伺服器記錄的收藏時間是 t0
      await settle();
      expect(client.serverFavorites, {'a': t0});
      return store;
    }

    test('本機離線時移除，期間別的裝置重新收藏（伺服器時間較新）→ 保留並拉回本機', () async {
      final store = await syncedWithA();

      client.failAll = const ApiException(null, 'offline');
      store.toggleFavorite('a');
      await settle();
      expect(store.favorites, isEmpty);
      client.failAll = null;
      client.serverFavorites['a'] = t2; // 別的裝置之後重新收藏
      client.calls.clear();

      await store.syncNow();

      expect(store.favorites, ['a']);
      expect(client.serverFavorites, {'a': t2});
      expect(client.calls, ['list']); // 沒有送出刪除
    });

    test('本機離線時移除，伺服器那筆沒有更新 → 以本機移除為準，刪除伺服器那筆', () async {
      final store = await syncedWithA();

      client.failAll = const ApiException(null, 'offline');
      store.toggleFavorite('a');
      await settle();
      client.failAll = null;

      await store.syncNow();

      expect(store.favorites, isEmpty);
      expect(client.serverFavorites, isEmpty);
    });
  });

  group('失敗不影響本機，之後補送', () {
    test('上傳失敗：本機照常，下次同步重送', () async {
      final store = makeStore();
      auth.signIn('fake-token');
      await settle();

      client.failAll = const ApiException(503);
      store.toggleFavorite('a');
      await settle();
      expect(store.favorites, ['a']);
      expect(client.serverFavorites, isEmpty);

      client.failAll = null;
      expect(await store.syncNow(), isTrue);
      expect(client.serverFavorites.keys, ['a']);
    });

    test('列表失敗（網路／401）：回 false，本機與同步狀態都不動', () async {
      client.serverFavorites['x'] = t0;
      final store = makeStore(favorites: ['a']);
      auth.signIn('fake-token');
      await settle();
      expect(store.favorites, ['x', 'a']);

      client.failNext = const ApiException(401);
      expect(await store.syncNow(), isFalse);
      client.failNext = const ApiException(null, 'timeout');
      expect(await store.syncNow(), isFalse);
      expect(store.favorites, ['x', 'a']);
    });

    test('重啟後同步狀態還在：不會把別處刪除的收藏又傳回去', () async {
      var store = makeStore();
      auth.signIn('fake-token');
      store.toggleFavorite('a');
      await settle();
      store.dispose();

      client.serverFavorites.remove('a');
      // 重啟：新的 store、同一份 shared_preferences，本機資料也從上次存檔還原。
      final restarted = makeStore(favorites: ['a'], withPrefs: prefs);
      await restarted.start();

      expect(restarted.favorites, isEmpty);
      expect(client.serverFavorites, isEmpty);
      store = restarted;
    });
  });

  group('登出', () {
    test('登出後不再呼叫 API；清掉同步狀態，換帳號登入不會誤刪', () async {
      final store = makeStore();
      auth.signIn('token-alice');
      store.toggleFavorite('alice-pose');
      await settle();
      expect(client.serverFavorites.keys, ['alice-pose']);

      auth.signOut();
      await settle();
      client.calls.clear();
      store.toggleFavorite('local-only');
      await settle();
      expect(client.calls, isEmpty);

      // 換成另一個帳號（伺服器上是空的）。
      client.serverFavorites.clear();
      auth.signIn('token-bob');
      await settle();

      // 本機的兩筆都上傳給新帳號，沒有被當成「別處刪除」而移除。
      expect(store.favorites.toSet(), {'alice-pose', 'local-only'});
      expect(client.serverFavorites.keys.toSet(), {'alice-pose', 'local-only'});
    });
  });

  group('同步進行中的操作', () {
    test('同步途中的收藏切換不會被蓋掉，之後補上傳', () async {
      client.serverFavorites['x'] = t0;
      final store = makeStore();
      final hold = Completer<void>();
      client.holdList = hold;
      auth.signIn('fake-token');
      await settle(); // 同步卡在 listFavorites

      store.toggleFavorite('mid-sync');
      expect(store.favorites, ['mid-sync']);
      hold.complete();
      client.holdList = null;
      await settle();

      expect(store.favorites.toSet(), {'x', 'mid-sync'});
      expect(client.serverFavorites.keys.toSet(), {'x', 'mid-sync'});
    });

    test('同步中同時多次觸發只會排一輪重跑', () async {
      final store = makeStore();
      auth.signIn('fake-token');
      await settle();
      client.calls.clear();

      final hold = Completer<void>();
      client.holdList = hold;
      final first = store.syncNow();
      unawaited(store.syncNow());
      unawaited(store.syncNow());
      hold.complete();
      client.holdList = null;
      await first;

      expect(client.calls.where((c) => c == 'list').length, 2);
    });
  });
}
