import 'package:flutter/services.dart';

import 'accessibility_settings.dart';

/// 觸覺回饋的種類。
enum HapticKind {
  /// 倒數每一秒。
  tick,

  /// 快門。
  shutter,

  /// 姿勢達成。
  achieved,
}

/// 語音朗讀的介面。TTS 套件選定後（待另開 issue）提供實作；
/// 目前預設是 [SilentVoiceSpeaker]，不發聲。
abstract class VoiceSpeaker {
  Future<void> speak(String text);
}

/// 不發聲的預設實作。
class SilentVoiceSpeaker implements VoiceSpeaker {
  const SilentVoiceSpeaker();

  @override
  Future<void> speak(String text) async {}
}

/// 拍攝流程發出觸覺與語音回饋的唯一出口，統一依 [AccessibilitySettings] 決定要不要發。
///
/// 拍攝畫面（倒數、快門、教練提示）要震動或朗讀時一律呼叫這裡，不要直接呼叫
/// `HapticFeedback`；使用者在「我的」關閉後，下一次呼叫就不再發出。
class CaptureFeedback {
  CaptureFeedback({
    required this.settings,
    this.speaker = const SilentVoiceSpeaker(),
    Future<void> Function(HapticKind kind)? haptic,
  }) : _haptic = haptic ?? _systemHaptic;

  final AccessibilitySettings settings;
  final VoiceSpeaker speaker;
  final Future<void> Function(HapticKind kind) _haptic;

  /// 觸覺回饋開啟時才震動。
  Future<void> haptic(HapticKind kind) async {
    if (!settings.haptics) return;
    await _haptic(kind);
  }

  /// 語音提示開啟時才朗讀 [text]。
  Future<void> speak(String text) async {
    if (!settings.voiceGuidance) return;
    await speaker.speak(text);
  }

  static Future<void> _systemHaptic(HapticKind kind) => switch (kind) {
    HapticKind.tick => HapticFeedback.selectionClick(),
    HapticKind.shutter => HapticFeedback.mediumImpact(),
    HapticKind.achieved => HapticFeedback.lightImpact(),
  };
}
