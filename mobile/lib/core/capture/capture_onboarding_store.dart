import 'package:flutter/foundation.dart';

/// 記錄使用者是否走完過腳架拍攝 onboarding。
///
/// 走完後，底部分頁列中央的相機鈕直接進入腳架拍攝畫面，不再重複教學。
/// 目前只存在記憶體（重開 App 會重來）；持久化在之後的 issue 換成本機儲存實作。
abstract class CaptureOnboardingStore implements Listenable {
  bool get isCompleted;

  void markCompleted();
}

/// 只存在記憶體的實作。
class InMemoryCaptureOnboardingStore extends ChangeNotifier
    implements CaptureOnboardingStore {
  InMemoryCaptureOnboardingStore({this._completed = false});

  bool _completed;

  @override
  bool get isCompleted => _completed;

  @override
  void markCompleted() {
    if (_completed) return;
    _completed = true;
    notifyListeners();
  }
}
