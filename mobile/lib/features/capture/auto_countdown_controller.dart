import 'dart:async';

import 'package:flutter/foundation.dart';

/// 自動倒數的判定參數。數字是開發期的起點，待實機量測後調整。
class AutoCountdownTuning {
  const AutoCountdownTuning({
    this.stableDuration = const Duration(seconds: 2),
    this.cancelGrace = const Duration(milliseconds: 400),
    this.noticeDuration = const Duration(seconds: 4),
  });

  /// 姿勢「到位」要連續維持這麼久，才自動開始倒數。
  final Duration stableDuration;

  /// 倒數中偏離姿勢要持續這麼久才取消，避免一兩個畫面的雜訊中斷倒數。
  final Duration cancelGrace;

  /// 取消原因在提示區停留多久。
  final Duration noticeDuration;
}

/// 自動倒數目前的階段。
enum AutoCountdownPhase {
  /// 使用者沒有開啟。
  off,

  /// 開啟了，但目前不能用（見 [AutoCountdownUnavailable]）。
  unavailable,

  /// 開啟中，等姿勢到位。
  waiting,

  /// 姿勢已到位，正在計算是否穩定。
  stabilizing,

  /// 自動啟動的倒數進行中。
  counting,
}

/// 自動倒數不能用的原因（要告訴使用者）。
enum AutoCountdownUnavailable {
  /// 即時教練被使用者關掉。
  coachOff,

  /// 即時教練暫停（AI 初始化失敗、裝置不支援或處理太慢）。
  coachPaused,

  /// 這個姿勢沒有經人工審核的參考姿勢，不會有比對提示。
  notCoachable,
}

/// 自動倒數被取消的原因（顯示在提示區）。
enum AutoCountdownNotice {
  /// 倒數中偏離了姿勢。
  deviated,

  /// 倒數中即時教練失效或被關閉。
  coachUnavailable,
}

/// 「姿勢穩定後自動倒數」的判定邏輯，不含任何畫面。
///
/// 輸入：[update]（即時教練是否可用、姿勢是否到位）。輸出：[onStart]（該開始倒數了）
/// 與 [onCancel]（該取消自動啟動的倒數了）。
///
/// - 開啟且可用時，姿勢連續「到位」[AutoCountdownTuning.stableDuration] 才觸發；
///   中途偏離就重算。
/// - 自動啟動的倒數中，偏離超過 [AutoCountdownTuning.cancelGrace] 即取消並留下
///   [notice]；即時教練失效也會取消。
/// - 倒數結束（拍完、被取消、手動快門接手）後，姿勢要先離開到位再回來才會再觸發，
///   不會連續自動拍。
/// - 手動倒數與手動快門不受影響：這個 controller 只管自己啟動的那一次倒數。
class AutoCountdownController extends ChangeNotifier {
  AutoCountdownController({
    required this.onStart,
    required this.onCancel,
    this.tuning = const AutoCountdownTuning(),
  });

  /// 穩定達標時呼叫：呼叫端要開始倒數，並在倒數結束時呼叫 [countdownEnded]。
  final VoidCallback onStart;

  /// 要取消自動啟動的倒數時呼叫。
  final VoidCallback onCancel;

  final AutoCountdownTuning tuning;

  bool _enabled = false;
  bool _achieved = false;
  AutoCountdownUnavailable? _unavailable;
  AutoCountdownPhase _phase = AutoCountdownPhase.off;
  AutoCountdownNotice? _notice;
  bool _autoCounting = false;
  bool _needsRelease = false;
  bool _disposed = false;
  Timer? _stableTimer;
  Timer? _graceTimer;
  Timer? _noticeTimer;

  /// 使用者是否開啟（不看目前能不能用）。
  bool get enabled => _enabled;

  AutoCountdownPhase get phase => _phase;

  /// 目前不能用的原因；能用時為 null。
  AutoCountdownUnavailable? get unavailable => _unavailable;

  /// 最近一次被取消的原因；null 表示沒有要顯示的。
  AutoCountdownNotice? get notice => _notice;

  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    _clearNotice();
    _evaluate();
  }

  /// 即時教練每次更新時呼叫。[unavailable] 為 null 代表可用；[achieved] 為
  /// 「姿勢到位」。
  void update({
    required AutoCountdownUnavailable? unavailable,
    required bool achieved,
  }) {
    if (_disposed) return;
    final unavailableChanged = unavailable != _unavailable;
    _unavailable = unavailable;
    _achieved = achieved;
    _evaluate();
    // 不能用的原因改變時（例如暫停換成關閉），說明文字要跟著換。
    if (unavailableChanged) notifyListeners();
  }

  /// 倒數結束（拍完、被取消或手動快門接手）時呼叫；不是自動啟動的倒數時沒有作用。
  void countdownEnded() {
    if (_disposed || !_autoCounting) return;
    _autoCounting = false;
    _stopGrace();
    _needsRelease = _achieved;
    _evaluate();
  }

  void _evaluate() {
    if (_disposed) return;
    if (!_enabled) {
      _stopStable();
      _stopGrace();
      if (_autoCounting) _cancelRunning(null);
      _setPhase(AutoCountdownPhase.off);
      return;
    }
    if (_unavailable != null) {
      _stopStable();
      _stopGrace();
      if (_autoCounting) _cancelRunning(AutoCountdownNotice.coachUnavailable);
      _setPhase(AutoCountdownPhase.unavailable);
      return;
    }
    if (_autoCounting) {
      if (_achieved) {
        _stopGrace();
      } else {
        _graceTimer ??= Timer(tuning.cancelGrace, _onGraceElapsed);
      }
      _setPhase(AutoCountdownPhase.counting);
      return;
    }
    if (_needsRelease) {
      if (_achieved) {
        _stopStable();
        _setPhase(AutoCountdownPhase.waiting);
        return;
      }
      _needsRelease = false;
    }
    if (_achieved) {
      _stableTimer ??= Timer(tuning.stableDuration, _onStable);
      _setPhase(AutoCountdownPhase.stabilizing);
    } else {
      _stopStable();
      _setPhase(AutoCountdownPhase.waiting);
    }
  }

  void _onStable() {
    _stableTimer = null;
    if (_disposed || !_enabled || _unavailable != null || !_achieved) return;
    _clearNotice();
    _autoCounting = true;
    _setPhase(AutoCountdownPhase.counting);
    onStart();
  }

  void _onGraceElapsed() {
    _graceTimer = null;
    if (_disposed || !_autoCounting || _achieved) return;
    _cancelRunning(AutoCountdownNotice.deviated);
    _evaluate();
  }

  /// 取消自動啟動的倒數；[reason] 不為 null 時留在提示區。
  void _cancelRunning(AutoCountdownNotice? reason) {
    _autoCounting = false;
    _stopGrace();
    _needsRelease = _achieved;
    if (reason != null) _showNotice(reason);
    onCancel();
  }

  void _showNotice(AutoCountdownNotice reason) {
    _noticeTimer?.cancel();
    _notice = reason;
    _noticeTimer = Timer(tuning.noticeDuration, _clearNotice);
    notifyListeners();
  }

  void _clearNotice() {
    _noticeTimer?.cancel();
    _noticeTimer = null;
    if (_notice == null) return;
    _notice = null;
    if (!_disposed) notifyListeners();
  }

  void _stopStable() {
    _stableTimer?.cancel();
    _stableTimer = null;
  }

  void _stopGrace() {
    _graceTimer?.cancel();
    _graceTimer = null;
  }

  void _setPhase(AutoCountdownPhase phase) {
    if (_phase == phase) return;
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stableTimer?.cancel();
    _graceTimer?.cancel();
    _noticeTimer?.cancel();
    super.dispose();
  }
}
