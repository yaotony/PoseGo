import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'capture_feedback.dart';

/// [TtsVoiceSpeaker] 需要的 TTS 引擎操作。薄介面，方便測試時換成假實作。
abstract class TtsEngine {
  Future<void> setLanguage(String language);
  Future<void> setSpeechRate(double rate);
  Future<void> stop();
  Future<void> speak(String text);
  Future<void> awaitSpeakCompletion(bool awaitCompletion);

  /// 平台專屬的一次性設定（iOS audio session 等）。
  Future<void> configurePlatform();
}

/// 包 `flutter_tts` 的正式實作。
class FlutterTtsEngine implements TtsEngine {
  FlutterTtsEngine([FlutterTts? tts]) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;

  @override
  Future<void> setLanguage(String language) => _tts.setLanguage(language);

  @override
  Future<void> setSpeechRate(double rate) => _tts.setSpeechRate(rate);

  @override
  Future<void> stop() => _tts.stop();

  @override
  Future<void> speak(String text) => _tts.speak(text);

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) =>
      _tts.awaitSpeakCompletion(awaitCompletion);

  @override
  Future<void> configurePlatform() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    // 靜音開關下也要出聲（拍照場景使用者預期會聽到），並與相機共存、壓低其他聲音。
    await _tts.setSharedInstance(true);
    await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
      IosTextToSpeechAudioCategoryOptions.mixWithOthers,
      IosTextToSpeechAudioCategoryOptions.duckOthers,
    ], IosTextToSpeechAudioMode.voicePrompt);
  }
}

/// 用系統 TTS 朗讀的 [VoiceSpeaker]。
///
/// 語言依 [locale]：zh 開頭用 `zh-TW`，其他用 `en-US`。每次朗讀前先停掉上一句。
/// 任何 TTS 錯誤都吞掉並退回不出聲，不影響拍攝畫面。
class TtsVoiceSpeaker implements VoiceSpeaker {
  TtsVoiceSpeaker({required this._locale, TtsEngine? engine})
    : _engine = engine ?? FlutterTtsEngine();

  static const speechRate = 0.5;

  final Locale Function() _locale;
  final TtsEngine _engine;
  Future<void>? _init;
  bool _disabled = false;
  String? _language;

  Future<void> _initialize() async {
    await _engine.configurePlatform();
    await _engine.awaitSpeakCompletion(false);
    await _engine.setSpeechRate(speechRate);
  }

  @override
  Future<void> speak(String text) async {
    if (_disabled || text.isEmpty) return;
    try {
      await (_init ??= _initialize());
      final language = _locale().languageCode == 'zh' ? 'zh-TW' : 'en-US';
      if (language != _language) {
        await _engine.setLanguage(language);
        _language = language;
      }
      await _engine.stop();
      await _engine.speak(text);
    } catch (e) {
      // 初始化失敗（沒有 TTS 引擎等）就之後都不出聲；單次朗讀失敗只略過這一句。
      if (_language == null) _disabled = true;
      debugPrint('TTS 朗讀失敗，略過：$e');
    }
  }
}
