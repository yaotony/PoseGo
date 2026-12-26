import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/accessibility/tts_voice_speaker.dart';

class _FakeEngine implements TtsEngine {
  final calls = <String>[];
  Object? failOn;

  Future<void> _record(String call) async {
    if (failOn == call.split(':').first) throw StateError('fail $call');
    calls.add(call);
  }

  @override
  Future<void> setLanguage(String language) => _record('setLanguage:$language');

  @override
  Future<void> setSpeechRate(double rate) => _record('setSpeechRate:$rate');

  @override
  Future<void> stop() => _record('stop');

  @override
  Future<void> speak(String text) => _record('speak:$text');

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) =>
      _record('awaitSpeakCompletion:$awaitCompletion');

  @override
  Future<void> configurePlatform() => _record('configurePlatform');
}

void main() {
  late _FakeEngine engine;
  var locale = const Locale('zh', 'TW');

  TtsVoiceSpeaker make() =>
      TtsVoiceSpeaker(locale: () => locale, engine: engine);

  setUp(() {
    engine = _FakeEngine();
    locale = const Locale('zh', 'TW');
  });

  test('中文語系用 zh-TW，語速 0.5', () async {
    await make().speak('三');
    expect(engine.calls, contains('setLanguage:zh-TW'));
    expect(engine.calls, contains('setSpeechRate:0.5'));
  });

  test('非中文語系用 en-US', () async {
    locale = const Locale('en');
    await make().speak('three');
    expect(engine.calls, contains('setLanguage:en-US'));
  });

  test('speak 前先 stop，再 speak', () async {
    await make().speak('3');
    final stop = engine.calls.indexOf('stop');
    expect(stop, isNonNegative);
    expect(engine.calls.indexOf('speak:3'), stop + 1);
  });

  test('語言只在變更時重設', () async {
    final speaker = make();
    await speaker.speak('1');
    await speaker.speak('2');
    expect(engine.calls.where((c) => c.startsWith('setLanguage')).length, 1);
    locale = const Locale('en');
    await speaker.speak('3');
    expect(engine.calls.where((c) => c.startsWith('setLanguage')).length, 2);
    expect(
      engine.calls.where((c) => c.startsWith('configurePlatform')).length,
      1,
    );
  });

  test('engine 丟例外時不往外丟', () async {
    engine.failOn = 'speak';
    await make().speak('3');
    engine.failOn = 'configurePlatform';
    final speaker = make();
    await speaker.speak('3');
    await speaker.speak('2');
  });

  test('初始化失敗後退回不出聲', () async {
    engine.failOn = 'configurePlatform';
    final speaker = make();
    await speaker.speak('3');
    engine.failOn = null;
    await speaker.speak('2');
    expect(engine.calls.where((c) => c.startsWith('speak')), isEmpty);
  });
}
