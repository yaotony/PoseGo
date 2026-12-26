import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 拍攝設定（#94）：倒數秒數、連拍張數、取景格線、前鏡頭鏡像。
///
/// 存在本機，由設定頁與拍攝畫面的設定面板共用；拍攝畫面建立 ShutterController 時
/// 以這裡的值當初始值，面板改動時也寫回來。
@immutable
class CaptureSettingsValues {
  const CaptureSettingsValues({
    this.countdownSeconds = 5,
    this.burst = 1,
    this.grid = true,
    this.mirrorFront = true,
  });

  /// 0 = 關（按快門直接拍）。
  final int countdownSeconds;
  final int burst;

  /// 取景畫面是否疊三分格線（構圖輔助的九宮格）。
  final bool grid;

  /// 前鏡頭預覽是否鏡像（像照鏡子）。camera 套件預設鏡像，關閉時翻轉一次。
  final bool mirrorFront;

  CaptureSettingsValues copyWith({
    int? countdownSeconds,
    int? burst,
    bool? grid,
    bool? mirrorFront,
  }) => CaptureSettingsValues(
    countdownSeconds: countdownSeconds ?? this.countdownSeconds,
    burst: burst ?? this.burst,
    grid: grid ?? this.grid,
    mirrorFront: mirrorFront ?? this.mirrorFront,
  );

  @override
  bool operator ==(Object other) =>
      other is CaptureSettingsValues &&
      other.countdownSeconds == countdownSeconds &&
      other.burst == burst &&
      other.grid == grid &&
      other.mirrorFront == mirrorFront;

  @override
  int get hashCode => Object.hash(countdownSeconds, burst, grid, mirrorFront);
}

abstract class CaptureSettingsStore {
  CaptureSettingsValues load();

  void save(CaptureSettingsValues values);
}

class InMemoryCaptureSettingsStore implements CaptureSettingsStore {
  InMemoryCaptureSettingsStore([this._values = const CaptureSettingsValues()]);

  CaptureSettingsValues _values;

  @override
  CaptureSettingsValues load() => _values;

  @override
  void save(CaptureSettingsValues values) => _values = values;
}

/// 用 shared_preferences 存在本機；寫入不等結果。
class SharedPrefsCaptureSettingsStore implements CaptureSettingsStore {
  SharedPrefsCaptureSettingsStore(this._prefs);

  static const countdownKey = 'posego.capture.countdown';
  static const burstKey = 'posego.capture.burst';
  static const gridKey = 'posego.capture.grid';
  static const mirrorKey = 'posego.capture.mirrorFront';

  final SharedPreferences _prefs;

  @override
  CaptureSettingsValues load() {
    const d = CaptureSettingsValues();
    return CaptureSettingsValues(
      countdownSeconds: _prefs.getInt(countdownKey) ?? d.countdownSeconds,
      burst: _prefs.getInt(burstKey) ?? d.burst,
      grid: _prefs.getBool(gridKey) ?? d.grid,
      mirrorFront: _prefs.getBool(mirrorKey) ?? d.mirrorFront,
    );
  }

  @override
  void save(CaptureSettingsValues values) {
    _prefs.setInt(countdownKey, values.countdownSeconds);
    _prefs.setInt(burstKey, values.burst);
    _prefs.setBool(gridKey, values.grid);
    _prefs.setBool(mirrorKey, values.mirrorFront);
  }
}

/// 可監聽的拍攝設定。
class CaptureSettings extends ChangeNotifier {
  CaptureSettings({CaptureSettingsStore? store})
    : _store = store ?? InMemoryCaptureSettingsStore() {
    _values = _store.load();
  }

  final CaptureSettingsStore _store;
  late CaptureSettingsValues _values;

  CaptureSettingsValues get values => _values;
  int get countdownSeconds => _values.countdownSeconds;
  int get burst => _values.burst;
  bool get grid => _values.grid;
  bool get mirrorFront => _values.mirrorFront;

  void _update(CaptureSettingsValues next) {
    if (next == _values) return;
    _values = next;
    _store.save(next);
    notifyListeners();
  }

  void setCountdownSeconds(int v) =>
      _update(_values.copyWith(countdownSeconds: v));
  void setBurst(int v) => _update(_values.copyWith(burst: v));
  void setGrid(bool v) => _update(_values.copyWith(grid: v));
  void setMirrorFront(bool v) => _update(_values.copyWith(mirrorFront: v));
}
