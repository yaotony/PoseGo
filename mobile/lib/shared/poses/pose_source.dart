import 'package:flutter/widgets.dart';

import '../../core/api/pose_api_client.dart';
import 'pose.dart';
import 'pose_catalog.dart';

/// 姿勢資料來源。預設 [local]（App 內建的 catalog，同步可用、離線也能用）；
/// [api] 讀後端的 `/poses`。
enum PoseSourceMode { local, api }

/// 目前畫面顯示的是不是退回本機資料，以及原因。
enum PoseSourceNotice {
  /// 沒有提示。
  none,

  /// 切到 API 來源但列表取不到，整份圖鑑改用本機 catalog。
  listFallback,

  /// 列表取得了，但某個姿勢的詳情取不到，該詳情改用本機內容。
  detailFallback,
}

/// 圖鑑、首頁、詳情與拍攝畫面共用的姿勢資料來源狀態。
///
/// - 本機模式：[poses] 是 [PoseCatalog.all]，沒有載入中狀態。
/// - API 模式：先取列表（[isLoading]）；失敗時退回本機 catalog 並設定
///   [notice] = [PoseSourceNotice.listFallback]，使用者可用 [reload] 重試。
/// - 詳情用 [detail] 取得：API 模式才會請求，失敗退回本機內容並設定
///   [PoseSourceNotice.detailFallback]。
class PoseSourceController extends ChangeNotifier {
  PoseSourceController({
    this._api,
    List<Pose> local = PoseCatalog.all,
    PoseSourceMode initialMode = PoseSourceMode.local,
  }) : _local = local,
       _poses = local,
       _mode = initialMode {
    if (initialMode == PoseSourceMode.api) _load();
  }

  final PoseApiClient? _api;
  final List<Pose> _local;

  PoseSourceMode _mode;
  List<Pose> _poses;
  bool _isLoading = false;
  PoseSourceNotice _notice = PoseSourceNotice.none;
  Map<String, Pose> _details = {};
  bool _disposed = false;

  /// 使用者選的來源。
  PoseSourceMode get mode => _mode;

  /// API 列表載入中。
  bool get isLoading => _isLoading;

  PoseSourceNotice get notice => _notice;

  /// 選了 API 但目前顯示的是本機資料。
  bool get isFallback => _notice == PoseSourceNotice.listFallback;

  /// 目前顯示的姿勢清單（順序即圖鑑順序）。
  List<Pose> get poses => _poses;

  /// 依 slug 找姿勢；找不到回傳 null。
  Pose? byId(String? id) {
    if (id == null) return null;
    for (final pose in _poses) {
      if (pose.slug == id) return pose;
    }
    return null;
  }

  /// 依 slug 找姿勢；找不到時回傳預設姿勢（拍攝畫面用）。
  Pose byIdOrDefault(String? id) =>
      byId(id) ?? PoseCatalog.byId(id) ?? PoseCatalog.defaultPose;

  Future<void> setMode(PoseSourceMode next) async {
    if (next == _mode) return;
    _mode = next;
    if (next == PoseSourceMode.local) {
      _poses = _local;
      _isLoading = false;
      _notice = PoseSourceNotice.none;
      _details = {};
      _loadToken++;
      notifyListeners();
      return;
    }
    await _load();
  }

  /// 重新向 API 取列表（API 模式下的「重試」）。本機模式不做事。
  Future<void> reload() async {
    if (_mode != PoseSourceMode.api) return;
    await _load();
  }

  /// 清除提示（使用者按關閉）。
  void dismissNotice() {
    if (_notice == PoseSourceNotice.none) return;
    _notice = PoseSourceNotice.none;
    notifyListeners();
  }

  /// 取得 [pose] 的完整內容。本機姿勢直接回傳；API 姿勢向後端取詳情（取過會快取），
  /// 失敗時回傳本機 catalog 的同一個姿勢（沒有就回傳原本的摘要）並設定提示。
  Future<Pose> detail(Pose pose) async {
    final api = _api;
    if (_mode != PoseSourceMode.api || pose.remoteId == null || api == null) {
      return pose;
    }
    final cached = _details[pose.slug];
    if (cached != null) return cached;
    final token = _loadToken;
    try {
      final full = await api.fetchDetail(pose);
      if (token == _loadToken) _details[pose.slug] = full;
      return full;
    } on PoseApiException {
      if (token == _loadToken && !_disposed) {
        _notice = PoseSourceNotice.detailFallback;
        notifyListeners();
      }
      return PoseCatalog.byId(pose.slug) ?? pose;
    }
  }

  // 切換來源或重載時遞增，丟掉過期請求的結果。
  int _loadToken = 0;

  Future<void> _load() async {
    final token = ++_loadToken;
    _isLoading = true;
    _notice = PoseSourceNotice.none;
    notifyListeners();
    List<Pose>? loaded;
    try {
      final api = _api;
      if (api == null) throw const PoseApiException('沒有設定 API client');
      loaded = await api.fetchPoses();
      if (loaded.isEmpty) throw const PoseApiException('API 回傳空的姿勢清單');
    } on PoseApiException {
      loaded = null;
    }
    if (token != _loadToken || _disposed) return;
    _isLoading = false;
    _details = {};
    if (loaded == null) {
      _poses = _local;
      _notice = PoseSourceNotice.listFallback;
    } else {
      _poses = loaded;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 把 [PoseSourceController] 提供給子樹；依賴它的 widget 在來源或載入狀態改變時重建。
class PoseSourceScope extends InheritedNotifier<PoseSourceController> {
  const PoseSourceScope({
    super.key,
    required PoseSourceController controller,
    required super.child,
  }) : super(notifier: controller);

  static PoseSourceController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PoseSourceScope>();
    assert(scope != null, '找不到 PoseSourceScope，請在 App 最外層包一層');
    return scope!.notifier!;
  }
}
