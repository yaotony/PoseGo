import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/pose/coach/coach_cue.dart';
import 'package:posego/features/capture/coach_prompt_panel.dart';
import 'package:posego/l10n/app_localizations.dart';

/// 教練提示不得出現的字詞（docs/COACH_PROMPT_COPY.md「禁用字詞」）。
/// 提示只描述動作，不評斷外貌、身材，不打分、不說對錯。
const _bannedZh = [
  '好看', '難看', '漂亮', '美', '醜', '帥', '可愛', '胖', '瘦', '身材', '臉', //
  '皮膚', '年輕', '老', '完美', '分數', '得分', '滿分', '錯', '不對', '失敗', //
  '不好', '太差', '比例',
];
const _bannedEn = [
  'beautiful', 'pretty', 'ugly', 'handsome', 'cute', 'attractive', //
  'flattering', 'fat', 'thin', 'slim', 'skinny', 'body shape', 'figure', //
  'face', 'skin', 'young', 'old', 'perfect', 'score', 'point', 'wrong', //
  'bad', 'fail', 'incorrect', 'proportion',
];

void main() {
  final zh = lookupAppLocalizations(const Locale('zh'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('每一條提示在兩個語系都有文案', () {
    for (final cue in CoachCue.values) {
      expect(coachCueText(zh, cue).trim(), isNotEmpty, reason: '$cue（zh）');
      expect(coachCueText(en, cue).trim(), isNotEmpty, reason: '$cue（en）');
    }
  });

  test('提示文案不含外貌評斷、打分或對錯字詞', () {
    for (final cue in CoachCue.values) {
      final textZh = coachCueText(zh, cue);
      for (final word in _bannedZh) {
        expect(
          textZh.contains(word),
          isFalse,
          reason: '$cue：「$textZh」含「$word」',
        );
      }
      final textEn = coachCueText(en, cue).toLowerCase();
      for (final word in _bannedEn) {
        expect(
          RegExp('\\b$word\\b').hasMatch(textEn),
          isFalse,
          reason: '$cue: "$textEn" contains "$word"',
        );
      }
    }
  });

  test('要調整的提示一次只講一個動作，用「一點」的語氣', () {
    for (final cue in CoachCue.values) {
      if (cue.isAchieved || cue == CoachCue.stepIntoFrame) continue;
      final text = coachCueText(zh, cue);
      expect(text, contains('一點'), reason: '$cue：「$text」');
      expect(text, isNot(contains('，')), reason: '$cue 只講一個動作');
      expect(coachCueText(en, cue), contains('a little'), reason: '$cue（en）');
    }
  });

  test('arb 裡的 coachCue* 與 CoachCue 一一對應（沒有多出來的文案）', () {
    final arb = jsonDecode(
      File('lib/l10n/app_zh.arb').readAsStringSync(),
    ) as Map<String, Object?>;
    final keys = arb.keys.where((k) => k.startsWith('coachCue')).toSet();
    final expected = {
      for (final cue in CoachCue.values)
        'coachCue${cue.name[0].toUpperCase()}${cue.name.substring(1)}',
    };
    expect(keys, expected);
  });

  test('文案清單文件列出每一條提示的中英文', () {
    final doc = File('../docs/COACH_PROMPT_COPY.md').readAsStringSync();
    for (final cue in CoachCue.values) {
      expect(doc, contains(coachCueText(zh, cue)), reason: '$cue（zh）');
      expect(doc, contains(coachCueText(en, cue)), reason: '$cue（en）');
    }
  });
}
