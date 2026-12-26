import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/poses/pose.dart';

/// 拍攝畫面的構圖輔助模式（#83）：疊在預覽上的輔助線。
enum CompositionMode {
  off('off'),
  thirds('thirds'),
  goldenSpiral('spiral'),
  diagonal('diagonal'),
  leadingLines('leading'),
  frameInFrame('frame'),
  centerSymmetry('center');

  const CompositionMode(this.slug);

  final String slug;

  static CompositionMode? bySlug(String? slug) {
    for (final m in values) {
      if (m.slug == slug) return m;
    }
    return null;
  }

  String label(AppLocalizations l10n) => switch (this) {
    CompositionMode.off => l10n.compositionModeOff,
    CompositionMode.thirds => l10n.compositionModeThirds,
    CompositionMode.goldenSpiral => l10n.compositionModeSpiral,
    CompositionMode.diagonal => l10n.compositionModeDiagonal,
    CompositionMode.leadingLines => l10n.compositionModeLeading,
    CompositionMode.frameInFrame => l10n.compositionModeFrame,
    CompositionMode.centerSymmetry => l10n.compositionModeCenter,
  };

  /// 畫面上方的一句提示（來自構圖指南）。
  String hint(AppLocalizations l10n) => switch (this) {
    CompositionMode.off => '',
    CompositionMode.thirds => l10n.compositionHintThirds,
    CompositionMode.goldenSpiral => l10n.compositionHintSpiral,
    CompositionMode.diagonal => l10n.compositionHintDiagonal,
    CompositionMode.leadingLines => l10n.compositionHintLeading,
    CompositionMode.frameInFrame => l10n.compositionHintFrame,
    CompositionMode.centerSymmetry => l10n.compositionHintCenter,
  };
}

/// 使用者選的模式；null 表示「自動」（依姿勢決定）。
abstract class CompositionGuideStore {
  CompositionMode? load();

  void save(CompositionMode? mode);
}

class InMemoryCompositionGuideStore implements CompositionGuideStore {
  InMemoryCompositionGuideStore([this._mode]);

  CompositionMode? _mode;

  @override
  CompositionMode? load() => _mode;

  @override
  void save(CompositionMode? mode) => _mode = mode;
}

/// 用 shared_preferences 存在本機；寫入不等結果。
class SharedPrefsCompositionGuideStore implements CompositionGuideStore {
  SharedPrefsCompositionGuideStore(this._prefs);

  static const key = 'posego.capture.composition';

  final SharedPreferences _prefs;

  @override
  CompositionMode? load() => CompositionMode.bySlug(_prefs.getString(key));

  @override
  void save(CompositionMode? mode) {
    if (mode == null) {
      _prefs.remove(key);
    } else {
      _prefs.setString(key, mode.slug);
    }
  }
}

/// 構圖輔助設定：使用者選擇（含「自動」）與依姿勢的預設模式。
class CompositionGuideSettings {
  CompositionGuideSettings({CompositionGuideStore? store})
    : _store = store ?? InMemoryCompositionGuideStore() {
    chosen = ValueNotifier<CompositionMode?>(_store.load());
  }

  final CompositionGuideStore _store;

  /// 使用者選的模式；null = 自動。
  late final ValueNotifier<CompositionMode?> chosen;

  void choose(CompositionMode? mode) {
    chosen.value = mode;
    _store.save(mode);
  }

  /// 目前要顯示的模式：使用者有選就用使用者的，否則依姿勢。
  CompositionMode modeFor(Pose? pose) => chosen.value ?? defaultFor(pose);

  /// 依姿勢 slug 的關鍵字猜預設模式；沒有線索就三分法。
  static CompositionMode defaultFor(Pose? pose) {
    final slug = pose?.slug ?? '';
    bool has(List<String> words) => words.any(slug.contains);
    if (has(const ['arch', 'door', 'window', 'frame', 'gate', 'tunnel'])) {
      return CompositionMode.frameInFrame;
    }
    if (has(const [
      'trail',
      'steps',
      'stairs',
      'path',
      'rail',
      'bridge',
      'ridge',
      'alley',
      'track',
    ])) {
      return CompositionMode.leadingLines;
    }
    if (has(const [
      'pillar',
      'column',
      'gazebo',
      'corridor',
      'hall',
      'temple',
      'mirror',
    ])) {
      return CompositionMode.centerSymmetry;
    }
    if (has(const ['jump', 'leap', 'lean', 'diagonal', 'slide'])) {
      return CompositionMode.diagonal;
    }
    return CompositionMode.thirds;
  }
}
