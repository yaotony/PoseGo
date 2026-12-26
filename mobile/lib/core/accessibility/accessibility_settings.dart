import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 無障礙設定的三個開關。
@immutable
class AccessibilityValues {
  const AccessibilityValues({
    this.voiceGuidance = true,
    this.haptics = true,
    this.largeText = false,
  });

  /// 語音提示（拍攝時朗讀教練提示與倒數）。
  final bool voiceGuidance;

  /// 觸覺回饋（倒數、快門、達成姿勢時的震動）。
  final bool haptics;

  /// 大字模式（整個 App 的文字再放大）。
  final bool largeText;

  AccessibilityValues copyWith({
    bool? voiceGuidance,
    bool? haptics,
    bool? largeText,
  }) => AccessibilityValues(
    voiceGuidance: voiceGuidance ?? this.voiceGuidance,
    haptics: haptics ?? this.haptics,
    largeText: largeText ?? this.largeText,
  );

  @override
  bool operator ==(Object other) =>
      other is AccessibilityValues &&
      other.voiceGuidance == voiceGuidance &&
      other.haptics == haptics &&
      other.largeText == largeText;

  @override
  int get hashCode => Object.hash(voiceGuidance, haptics, largeText);
}

/// 無障礙設定的持久化。
abstract class AccessibilityStore {
  AccessibilityValues load();

  void save(AccessibilityValues values);
}

/// 只存在記憶體的實作（測試與預設）。
class InMemoryAccessibilityStore implements AccessibilityStore {
  InMemoryAccessibilityStore([this._values = const AccessibilityValues()]);

  AccessibilityValues _values;

  @override
  AccessibilityValues load() => _values;

  @override
  void save(AccessibilityValues values) => _values = values;
}

/// 用 shared_preferences 存在本機的實作；寫入不等結果。
class SharedPrefsAccessibilityStore implements AccessibilityStore {
  SharedPrefsAccessibilityStore(this._prefs);

  static const voiceKey = 'posego.a11y.voice';
  static const hapticsKey = 'posego.a11y.haptics';
  static const largeTextKey = 'posego.a11y.largeText';

  final SharedPreferences _prefs;

  @override
  AccessibilityValues load() {
    const defaults = AccessibilityValues();
    return AccessibilityValues(
      voiceGuidance: _prefs.getBool(voiceKey) ?? defaults.voiceGuidance,
      haptics: _prefs.getBool(hapticsKey) ?? defaults.haptics,
      largeText: _prefs.getBool(largeTextKey) ?? defaults.largeText,
    );
  }

  @override
  void save(AccessibilityValues values) {
    _prefs.setBool(voiceKey, values.voiceGuidance);
    _prefs.setBool(hapticsKey, values.haptics);
    _prefs.setBool(largeTextKey, values.largeText);
  }
}

/// 無障礙設定。以 [AppServices] 注入，變更立即通知監聽者並寫入 [AccessibilityStore]。
///
/// - 大字模式由 `PoseGoApp` 以 MediaQuery 的 textScaler 套用到整個 App。
/// - 觸覺與語音由 `CaptureFeedback` 讀取，拍攝流程只透過它發出回饋。
class AccessibilitySettings extends ChangeNotifier {
  AccessibilitySettings({AccessibilityStore? store})
    : _store = store ?? InMemoryAccessibilityStore() {
    _values = _store.load();
  }

  /// 大字模式在系統字級之上再放大的倍率。
  static const largeTextFactor = 1.3;

  final AccessibilityStore _store;
  late AccessibilityValues _values;

  bool get voiceGuidance => _values.voiceGuidance;
  bool get haptics => _values.haptics;
  bool get largeText => _values.largeText;

  void setVoiceGuidance(bool value) =>
      _update(_values.copyWith(voiceGuidance: value));

  void setHaptics(bool value) => _update(_values.copyWith(haptics: value));

  void setLargeText(bool value) => _update(_values.copyWith(largeText: value));

  void _update(AccessibilityValues next) {
    if (next == _values) return;
    _values = next;
    _store.save(next);
    notifyListeners();
  }
}
