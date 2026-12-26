import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:posego/app/theme/posego_palette.dart';
import 'package:posego/l10n/app_localizations_en.dart';
import 'package:posego/l10n/app_localizations_zh.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_copy.dart';
import 'package:posego/shared/poses/pose_copy_en.dart';
import 'package:posego/shared/poses/pose_copy_zh.dart';

/// repo 根目錄的 catalog.json 是 416 個姿勢的唯一依據（測試在 mobile/ 下執行）。
Map<String, dynamic> _readCatalog() {
  final file = File('../assets/poses/catalog.json');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

/// 以句號切句，去掉空白。
List<String> _sentences(String text) =>
    text.split('。').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

void main() {
  final catalog = _readCatalog();
  final entries = (catalog['poses'] as List).cast<Map<String, dynamic>>();

  group('PoseCatalog 與 catalog.json 一致', () {
    test('姿勢數量、順序與 slug 相同', () {
      expect(entries, hasLength(416));
      expect(
        PoseCatalog.all.map((p) => p.slug).toList(),
        entries.map((e) => e['slug']).toList(),
      );
    });

    test('每個姿勢的場景、性別、難度、構圖、風格、相機角度、示範照路徑相同', () {
      for (final entry in entries) {
        final pose = PoseCatalog.byId(entry['slug'] as String)!;
        final reason = '姿勢 ${pose.slug}';
        expect(pose.scene.slug, entry['scene'], reason: reason);
        expect(pose.gender.code, entry['gender'], reason: reason);
        expect(pose.difficulty.slug, entry['difficulty'], reason: reason);
        expect(pose.framing.slug, entry['framing'], reason: reason);
        expect(pose.style.slug, entry['style'], reason: reason);
        expect(pose.cameraAngle.slug, entry['camera_angle'], reason: reason);
        expect(pose.imageAsset, entry['asset'], reason: reason);
        expect(pose.people, entry['people'] ?? 1, reason: reason);
        expect(pose.tags, entry['tags'] ?? const [], reason: reason);
      }
    });

    test('場景順序與 catalog.json 的 scenes 相同', () {
      final scenes = (catalog['scenes'] as List).cast<Map<String, dynamic>>();
      expect(
        PoseScene.values.map((s) => s.slug).toList(),
        scenes.map((s) => s['slug']).toList(),
      );
      final zh = AppLocalizationsZh();
      for (final scene in scenes) {
        final value = PoseScene.values.firstWhere(
          (s) => s.slug == scene['slug'],
        );
        expect(value.label(zh), scene['name']);
      }
    });

    test('8 個場景 × 女 20、男 20、2 人 6、3 人以上 4，依場景、女、男、2 人、3 人以上排列', () {
      // 分組鍵：(場景, 性別, 人數)；3 人以上都歸在 3。
      final groups = <(PoseScene, PoseGender, int)>[];
      for (final pose in PoseCatalog.all) {
        final key = (pose.scene, pose.gender, pose.people.clamp(1, 3));
        if (groups.isEmpty || groups.last != key) groups.add(key);
      }
      // 最後一個場景是手勢（#103）：2 人與 3 人以上混排，另有測試。
      final regular = PoseScene.values.where((s) => s != PoseScene.gesture);
      expect(groups.where((g) => g.$1 != PoseScene.gesture), [
        for (final scene in regular) ...[
          (scene, PoseGender.female, 1),
          (scene, PoseGender.male, 1),
          (scene, PoseGender.any, 2),
          (scene, PoseGender.any, 3),
        ],
      ]);
      for (final (scene, gender, people) in groups) {
        if (scene == PoseScene.gesture) continue;
        final expected = switch ((gender, people)) {
          (PoseGender.any, 2) => 6,
          (PoseGender.any, _) => 4,
          _ => 20,
        };
        expect(
          PoseCatalog.all.where(
            (p) =>
                p.scene == scene &&
                p.gender == gender &&
                p.people.clamp(1, 3) == people,
          ),
          hasLength(expected),
          reason: '$scene $gender $people 人',
        );
      }
    });

    test('手勢場景（#103）：最後一個場景，16 式、gender any、2 或 3 人、帶 gesture 標籤', () {
      expect(PoseScene.values.last, PoseScene.gesture);
      expect(PoseScene.gesture.label(AppLocalizationsZh()), '手勢');
      expect(PoseScene.gesture.label(AppLocalizationsEn()), 'Gestures');
      final gestures = PoseCatalog.all
          .where((p) => p.scene == PoseScene.gesture)
          .toList();
      expect(gestures, hasLength(16));
      // 手勢排在目錄最後，其他場景的姿勢都沒有標籤。
      expect(PoseCatalog.all.skip(400).toList(), gestures);
      for (final pose in gestures) {
        expect(pose.slug, startsWith('gesture-'));
        expect(pose.gender, PoseGender.any, reason: pose.slug);
        expect(pose.people, anyOf(2, 3), reason: pose.slug);
        expect(pose.tags, ['gesture'], reason: pose.slug);
        expect(pose.isGesture, isTrue);
        final entry = entries.firstWhere((e) => e['slug'] == pose.slug);
        expect(entry['tags'], ['gesture'], reason: pose.slug);
      }
      expect(gestures.where((p) => p.people == 2), hasLength(8));
      expect(gestures.where((p) => p.people == 3), hasLength(8));
      for (final pose in PoseCatalog.all.where((p) => !p.isGesture)) {
        expect(pose.tags, isEmpty, reason: pose.slug);
      }
      // 口號連動用到的兩式。
      expect(PoseCatalog.byId('gesture-finger-heart'), isNotNull);
      expect(PoseCatalog.byId('gesture-number-2026'), isNotNull);
    });

    test('多人姿勢：性別 any、slug 含 duo／group、1 人姿勢人數為 1', () {
      final multi = PoseCatalog.all.where((p) => p.people > 1).toList();
      expect(multi, hasLength(96));
      for (final pose in multi) {
        expect(pose.gender, PoseGender.any, reason: pose.slug);
        if (pose.isGesture) continue;
        expect(
          pose.slug,
          contains(pose.people == 2 ? '-duo-' : '-group-'),
          reason: pose.slug,
        );
      }
      expect(multi.where((p) => p.people == 2), hasLength(56));
      expect(multi.where((p) => p.people >= 3), hasLength(40));
      expect(
        PoseCatalog.all
            .where((p) => p.people == 1)
            .every((p) => p.gender != PoseGender.any),
        isTrue,
      );
    });

    test('貼紙填色：不用紅白；同組連續 4 式各不相同；首頁女 2＋男 2 預覽 4 色不同', () {
      for (final scene in PoseScene.values.where(
        (s) => s != PoseScene.gesture,
      )) {
        final female = PoseCatalog.all
            .where((p) => p.scene == scene && p.gender == PoseGender.female)
            .toList();
        final male = PoseCatalog.all
            .where((p) => p.scene == scene && p.gender == PoseGender.male)
            .toList();
        for (final group in [female, male]) {
          for (final pose in group) {
            expect(pose.tone, isNot(StickerTone.red), reason: pose.slug);
            expect(pose.tone, isNot(StickerTone.white), reason: pose.slug);
          }
          for (var i = 0; i + 4 <= group.length; i++) {
            final tones = group.sublist(i, i + 4).map((p) => p.tone).toSet();
            expect(tones, hasLength(4), reason: '$scene 第 ${i + 1} 式起連續 4 式');
          }
        }
        final preview = [...female.take(2), ...male.take(2)];
        expect(
          preview.map((p) => p.tone).toSet(),
          hasLength(4),
          reason: '$scene 預覽',
        );
      }
    });

    test('byId 找不到時回傳 null，byIdOrDefault 回傳預設姿勢', () {
      expect(PoseCatalog.byId('city-007'), isNull);
      expect(PoseCatalog.byId(null), isNull);
      expect(PoseCatalog.byIdOrDefault('nope').slug, 'beach-look-back');
    });
  });

  group('姿勢文案', () {
    test('繁中與英文都涵蓋全部 416 個姿勢，沒有多餘的 slug', () {
      final slugs = PoseCatalog.all.map((p) => p.slug).toSet();
      expect(poseCopyZh.keys.toSet(), slugs);
      expect(poseCopyEn.keys.toSet(), slugs);
    });

    test('多人姿勢的身體五段都有寫出不只一個人怎麼擺', () {
      // 多人文案要用「左邊的人」「每個人」「母親」等字眼交代每個人，不能寫得像 1 人姿勢。
      final who = RegExp('人|母親|父親|女兒|兒子|大家|朋友|長輩|子女|旁邊|隔壁|兩側');
      for (final pose in PoseCatalog.all.where((p) => p.people > 1)) {
        final copy = poseCopyZh[pose.slug]!;
        for (final part in copy.body.all) {
          expect(
            who.hasMatch(part),
            isTrue,
            reason: '${pose.slug} 身體部位沒有交代各人的擺法：$part',
          );
        }
      }
    });

    test('繁中姿勢名與 catalog.json 的 name 相同', () {
      for (final entry in entries) {
        expect(poseCopyZh[entry['slug']]!.name, entry['name']);
      }
    });

    test('身體部位各 1 句；相機、構圖、安全各 2 到 4 句', () {
      for (final MapEntry(key: slug, value: copy) in poseCopyZh.entries) {
        for (final part in copy.body.all) {
          expect(_sentences(part), hasLength(1), reason: '$slug 身體部位：$part');
        }
        for (final (label, text) in [
          ('相機擺位', copy.camera),
          ('構圖提示', copy.framing),
          ('安全注意', copy.safety),
        ]) {
          final count = _sentences(text).length;
          expect(
            count,
            inInclusiveRange(2, 4),
            reason: '$slug $label：$count 句',
          );
        }
      }
      for (final MapEntry(key: slug, value: copy) in poseCopyEn.entries) {
        for (final text in [
          copy.name,
          ...copy.body.all,
          copy.camera,
          copy.framing,
          copy.safety,
        ]) {
          expect(text.trim(), isNotEmpty, reason: '$slug 英文');
        }
      }
    });

    test('繁中文案沒有重複套用同一句', () {
      final seen = <String, String>{};
      for (final MapEntry(key: slug, value: copy) in poseCopyZh.entries) {
        final texts = [
          ...copy.body.all,
          copy.camera,
          copy.framing,
          copy.safety,
        ];
        for (final sentence in texts.expand(_sentences)) {
          // 很短的句子（例如「腰挺直」）允許重複，避免為了測試硬改口語。
          if (sentence.length < 12) continue;
          expect(
            seen[sentence],
            isNull,
            reason: '「$sentence」同時出現在 ${seen[sentence]} 與 $slug',
          );
          seen[sentence] = slug;
        }
      }
    });

    test('PoseCopy.of 依語系選文案，找不到 slug 時不崩潰', () {
      final zh = AppLocalizationsZh();
      final en = AppLocalizationsEn();
      expect(PoseCopy.of(zh, 'wall-arms-up').name, '靠牆張手');
      expect(PoseCopy.of(en, 'wall-arms-up').name, 'Wall arms up');
      expect(PoseCopy.of(zh, 'nope').name, 'nope');
      expect(PoseCopy.maybeOf(zh, 'nope'), isNull);
    });
  });
}
