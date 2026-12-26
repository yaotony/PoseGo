import 'package:flutter/foundation.dart';

import '../consent/consent_store.dart';

/// 即時姿勢教練（裝置端 MediaPipe）的使用者設定。
///
/// 開關就是「裝置端姿勢辨識」的同意狀態：撤回後拍攝畫面不建立 MediaPipe task，
/// 因此也不會產生 MediaPipe 使用量 metrics（見 docs/DATA_PRIVACY_SECURITY.md）。
/// 狀態存在 [ConsentStore]（本機持久化，附時間與政策版本）。
class LiveCoachSettings {
  /// [enabled] 只給測試使用：沒有傳 [consent] 時，用它建立記憶體的
  /// [InMemoryConsentStore] 並寫入一筆「已在同意畫面回答」的決定。
  LiveCoachSettings({ConsentStore? consent, bool? enabled})
    : consent = consent ?? InMemoryConsentStore() {
    if (consent == null && enabled != null) {
      this.consent.setGranted(
        ConsentPurpose.onDeviceLiveCoach,
        enabled,
        source: ConsentSource.prompt,
      );
    }
    this.enabled = _ConsentListenable(
      this.consent,
      ConsentPurpose.onDeviceLiveCoach,
    );
  }

  final ConsentStore consent;

  /// 是否啟用即時教練（唯讀；用 [setEnabled] 變更）。
  late final ValueListenable<bool> enabled;

  void setEnabled(bool value) =>
      consent.setGranted(ConsentPurpose.onDeviceLiveCoach, value);
}

/// 把 [ConsentStore] 中某個用途的狀態包成 [ValueListenable]。
class _ConsentListenable extends ChangeNotifier
    implements ValueListenable<bool> {
  _ConsentListenable(this._store, this._purpose)
    : _value = _store.isGranted(_purpose) {
    _store.addListener(_sync);
  }

  final ConsentStore _store;
  final ConsentPurpose _purpose;
  bool _value;

  @override
  bool get value => _value;

  void _sync() {
    final next = _store.isGranted(_purpose);
    if (next == _value) return;
    _value = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _store.removeListener(_sync);
    super.dispose();
  }
}
