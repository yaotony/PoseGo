import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 使用者的姿勢收藏與最近開啟紀錄（以姿勢 slug 識別）。
///
/// 畫面只依賴這個介面；資料存在本機、不需登入。登入後由
/// `SyncedPoseCollectionStore`（#39）包住本機實作做雙向同步，畫面不用改。
abstract class PoseCollectionStore implements Listenable {
  /// 最近開啟最多保留的筆數。
  static const maxRecents = 10;

  /// 收藏的 slug，最新加入的在最前面。
  List<String> get favorites;

  /// 最近開啟的 slug，最近的在最前面，最多 [maxRecents] 筆。
  List<String> get recents;

  bool isFavorite(String slug);

  /// 已收藏就取消，否則加入；回傳切換後是否為收藏。
  bool toggleFavorite(String slug);

  /// 記錄開啟了某個姿勢：移到最近使用最前面，超過 [maxRecents] 筆就捨棄最舊的。
  void recordOpened(String slug);

  /// 同步用：套用伺服器端的變更，不算使用者操作。
  ///
  /// [addToFront] 依序放到收藏最前面（已收藏的略過），[remove] 從收藏移除。
  void applyRemoteFavorites({
    List<String> addToFront = const [],
    Set<String> remove = const {},
  });

  /// 清除這支手機上的收藏與最近開啟（刪除帳號時用）。不會同步到伺服器。
  void clear();
}

/// 純記憶體實作：測試用，也是 [AppServices] 沒指定時的預設值（重開 App 會清空）。
class InMemoryPoseCollectionStore extends ChangeNotifier
    implements PoseCollectionStore {
  InMemoryPoseCollectionStore({
    Iterable<String> favorites = const [],
    Iterable<String> recents = const [],
  }) : _favorites = List.of(favorites),
       _recents = List.of(recents)
           .take(PoseCollectionStore.maxRecents)
           .toList();

  final List<String> _favorites;
  final List<String> _recents;

  @override
  List<String> get favorites => List.unmodifiable(_favorites);

  @override
  List<String> get recents => List.unmodifiable(_recents);

  @override
  bool isFavorite(String slug) => _favorites.contains(slug);

  @override
  bool toggleFavorite(String slug) {
    final nowFavorite = !_favorites.remove(slug);
    if (nowFavorite) _favorites.insert(0, slug);
    persist(_favorites, _recents);
    notifyListeners();
    return nowFavorite;
  }

  @override
  void recordOpened(String slug) {
    if (_recents.isNotEmpty && _recents.first == slug) return;
    _recents
      ..remove(slug)
      ..insert(0, slug);
    if (_recents.length > PoseCollectionStore.maxRecents) {
      _recents.removeRange(PoseCollectionStore.maxRecents, _recents.length);
    }
    persist(_favorites, _recents);
    notifyListeners();
  }

  @override
  void applyRemoteFavorites({
    List<String> addToFront = const [],
    Set<String> remove = const {},
  }) {
    final before = List.of(_favorites);
    _favorites.removeWhere(remove.contains);
    final fresh = addToFront
        .where((slug) => !_favorites.contains(slug))
        .toSet()
        .toList();
    _favorites.insertAll(0, fresh);
    if (listEquals(before, _favorites)) return;
    persist(_favorites, _recents);
    notifyListeners();
  }

  @override
  void clear() {
    if (_favorites.isEmpty && _recents.isEmpty) return;
    _favorites.clear();
    _recents.clear();
    persist(_favorites, _recents);
    notifyListeners();
  }

  /// 資料變動後的掛鉤，持久化實作在這裡寫入。
  @protected
  void persist(List<String> favorites, List<String> recents) {}
}

/// 用 shared_preferences 存在本機的實作。
///
/// 啟動時先 `await SharedPreferences.getInstance()` 取得實例（見 `main.dart`），
/// 讀取同步；寫入不等結果，失敗時記憶體的狀態仍是準的，下次變動會再寫一次。
class SharedPrefsPoseCollectionStore extends InMemoryPoseCollectionStore {
  SharedPrefsPoseCollectionStore(this._prefs)
    : super(
        favorites: _prefs.getStringList(favoritesKey) ?? const [],
        recents: _prefs.getStringList(recentsKey) ?? const [],
      );

  static const favoritesKey = 'posego.favorites';
  static const recentsKey = 'posego.recents';

  final SharedPreferences _prefs;

  @override
  void persist(List<String> favorites, List<String> recents) {
    _prefs.setStringList(favoritesKey, favorites);
    _prefs.setStringList(recentsKey, recents);
  }
}
