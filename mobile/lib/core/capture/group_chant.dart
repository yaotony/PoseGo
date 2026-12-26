import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 團體口號（#102）：倒數時念問句，大家一起喊答案。
@immutable
class GroupChant {
  const GroupChant({
    required this.id,
    required this.prompt,
    required this.answer,
    this.tags = const {},
    this.gestureId,
  });

  factory GroupChant.fromJson(Map<String, dynamic> json) => GroupChant(
    id: json['id'] as String,
    prompt: json['prompt'] as String,
    answer: json['answer'] as String,
    tags: {for (final t in (json['tags'] as List? ?? const [])) t as String},
    gestureId: json['gestureId'] as String?,
  );

  final String id;

  /// 倒數剩 2 秒時念的問句。
  final String prompt;

  /// 大家一起喊的答案；用全形括號包住（例如「（比心）」）代表是動作不是喊的。
  final String answer;
  final Set<String> tags;

  /// 搭配的手勢（#103），可選。
  final String? gestureId;

  /// 答案是動作而不是喊的。
  bool get isGesture => answer.startsWith('（') && answer.endsWith('）');

  /// 去掉動作括號的答案文字。
  String get answerText =>
      isGesture ? answer.substring(1, answer.length - 1) : answer;

  @override
  bool operator ==(Object other) => other is GroupChant && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// 口號的分組順序（也是面板由上到下的順序）。
const chantTagOrder = [
  'classic',
  'couple',
  'family',
  'friends',
  'seasonal',
  'gesture',
];

/// 從 assets 載入口號清單；載入後快取，同一個 store 只讀一次。
class GroupChantStore {
  GroupChantStore({this._bundle, this.assetPath = defaultAsset});

  /// 直接給定清單（不讀 assets），測試與預覽用。
  GroupChantStore.fixed(List<GroupChant> chants)
    : _bundle = null,
      assetPath = defaultAsset,
      _cache = Future.value(List.unmodifiable(chants));

  static const defaultAsset = 'assets/chants/chants.json';

  final AssetBundle? _bundle;
  final String assetPath;
  Future<List<GroupChant>>? _cache;

  Future<List<GroupChant>> load() => _cache ??= _read();

  Future<List<GroupChant>> _read() async {
    try {
      final raw = await (_bundle ?? rootBundle).loadString(assetPath);
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return List.unmodifiable([
        for (final c in json['chants'] as List)
          GroupChant.fromJson(c as Map<String, dynamic>),
      ]);
    } catch (e) {
      // 讀不到清單就當沒有口號，不影響拍攝；下次進畫面再試。
      debugPrint('載入團體口號失敗：$e');
      _cache = null;
      return const [];
    }
  }

  /// 依第一個 tag 分組（每則只出現一次），組別依 [chantTagOrder]。
  static Map<String, List<GroupChant>> grouped(Iterable<GroupChant> chants) {
    final out = <String, List<GroupChant>>{};
    for (final tag in chantTagOrder) {
      final inTag = [
        for (final c in chants)
          if (c.tags.isNotEmpty && c.tags.first == tag) c,
      ];
      if (inTag.isNotEmpty) out[tag] = inTag;
    }
    return out;
  }
}

abstract class ChantSettingsStore {
  bool get enabled;
  bool get showForSolo;
  String? get selectedId;

  void save({
    required bool enabled,
    required bool showForSolo,
    required String? selectedId,
  });
}

class InMemoryChantSettingsStore implements ChantSettingsStore {
  @override
  bool enabled = true;
  @override
  bool showForSolo = false;
  @override
  String? selectedId;

  @override
  void save({
    required bool enabled,
    required bool showForSolo,
    required String? selectedId,
  }) {
    this.enabled = enabled;
    this.showForSolo = showForSolo;
    this.selectedId = selectedId;
  }
}

class SharedPrefsChantSettingsStore implements ChantSettingsStore {
  SharedPrefsChantSettingsStore(this._prefs);

  static const enabledKey = 'posego.chant.enabled';
  static const soloKey = 'posego.chant.showForSolo';
  static const selectedKey = 'posego.chant.selectedId';

  final SharedPreferences _prefs;

  @override
  bool get enabled => _prefs.getBool(enabledKey) ?? true;
  @override
  bool get showForSolo => _prefs.getBool(soloKey) ?? false;
  @override
  String? get selectedId => _prefs.getString(selectedKey);

  @override
  void save({
    required bool enabled,
    required bool showForSolo,
    required String? selectedId,
  }) {
    _prefs.setBool(enabledKey, enabled);
    _prefs.setBool(soloKey, showForSolo);
    if (selectedId == null) {
      _prefs.remove(selectedKey);
    } else {
      _prefs.setString(selectedKey, selectedId);
    }
  }
}

/// 團體口號設定：開關、單人也顯示、選定的口號（null＝隨機）。
class ChantSettings extends ChangeNotifier {
  ChantSettings({ChantSettingsStore? store})
    : _store = store ?? InMemoryChantSettingsStore() {
    _enabled = _store.enabled;
    _showForSolo = _store.showForSolo;
    _selectedId = _store.selectedId;
  }

  final ChantSettingsStore _store;
  late bool _enabled;
  late bool _showForSolo;
  String? _selectedId;

  bool get enabled => _enabled;
  bool get showForSolo => _showForSolo;

  /// 選定的口號 id；null＝每次倒數隨機抽一則。
  String? get selectedId => _selectedId;

  void setEnabled(bool v) {
    if (v == _enabled) return;
    _enabled = v;
    _persist();
  }

  void setShowForSolo(bool v) {
    if (v == _showForSolo) return;
    _showForSolo = v;
    _persist();
  }

  void select(String? id) {
    if (id == _selectedId) return;
    _selectedId = id;
    _persist();
  }

  void _persist() {
    _store.save(
      enabled: _enabled,
      showForSolo: _showForSolo,
      selectedId: _selectedId,
    );
    notifyListeners();
  }
}
