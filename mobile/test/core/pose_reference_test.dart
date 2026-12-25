import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/pose/coach/pose_coach.dart';
import 'package:posego/core/pose/coach/coach_cue.dart';
import 'package:posego/core/pose/coach/pose_reference.dart';
import 'package:posego/core/pose/coach/pose_reference_recorder.dart';
import 'package:posego/core/pose/coach/pose_reference_repository.dart';
import 'package:posego/shared/poses/pose_catalog.dart';

import '../helpers/coach_fakes.dart';

Map<String, Object?> _json(String text) =>
    (jsonDecode(text) as Map).cast<String, Object?>();

void main() {
  group('參考姿勢檔（assets/poses/references）', () {
    final files =
        Directory('assets/poses/references')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    test('每個檔案都能解析，檔名、slug 與姿勢清單一致', () {
      expect(files, isNotEmpty);
      final slugs = PoseCatalog.all.map((p) => p.slug).toSet();
      for (final file in files) {
        final reference = PoseReference.fromJson(
          _json(file.readAsStringSync()),
        );
        final name = file.uri.pathSegments.last.replaceAll('.json', '');
        expect(reference.slug, name, reason: file.path);
        expect(slugs, contains(reference.slug), reason: file.path);
      }
    });

    test('已標審核的檔案都有審核者與日期（目前沒有已審核姿勢，待實機覆核）', () {
      final reviewed = [
        for (final file in files)
          PoseReference.fromJson(_json(file.readAsStringSync())),
      ].where((r) => r.reviewed).toList();
      for (final r in reviewed) {
        expect(r.reviewedBy, isNotEmpty, reason: r.slug);
        expect(DateTime.tryParse(r.reviewedAt!), isNotNull, reason: r.slug);
        expect(r.coachable, isTrue, reason: r.slug);
      }
    });

    test('尚未實機覆核的姿勢不會產生提示', () {
      for (final slug in [
        'wall-arms-up',
        'landmark-jump',
        'landmark-arms-cross',
        'mountain-point-far',
      ]) {
        final reference = loadReferenceAsset(slug);
        expect(reference.reviewed, isFalse, reason: slug);
        expect(reference.reviewedBy, isNull, reason: slug);
        expect(reference.coachable, isFalse, reason: slug);
      }
    });

    test('有未審核的範例檔，且不會產生提示', () {
      final reference = loadReferenceAsset('garden-bench-relax');
      expect(reference.reviewed, isFalse);
      expect(reference.coachable, isFalse);
    });
  });

  group('格式檢查', () {
    Map<String, Object?> base() => {
      'schemaVersion': 1,
      'slug': 'wall-arms-up',
      'reviewed': true,
      'reviewedBy': 'owner',
      'reviewedAt': '2026-12-25',
      'angles': [
        {'joint': 'leftShoulder', 'target': 148, 'tolerance': 20},
      ],
    };

    test('合法的最小檔案', () {
      final r = PoseReference.fromJson(base());
      expect(r.angles.single.joint, CoachJoint.leftShoulder);
      expect(r.mirrorable, isTrue);
    });

    test('標成已審核但沒有審核者或日期時拒絕', () {
      expect(
        () => PoseReference.fromJson(base()..remove('reviewedBy')),
        throwsFormatException,
      );
      expect(
        () => PoseReference.fromJson(base()..['reviewedAt'] = '昨天'),
        throwsFormatException,
      );
    });

    test('未知關節、超出範圍的角度、重複關節、版本不符時拒絕', () {
      expect(
        () => PoseReference.fromJson(
          base()
            ..['angles'] = [
              {'joint': 'leftWrist', 'target': 90, 'tolerance': 20},
            ],
        ),
        throwsFormatException,
      );
      expect(
        () => PoseReference.fromJson(
          base()
            ..['angles'] = [
              {'joint': 'leftKnee', 'target': 200, 'tolerance': 20},
            ],
        ),
        throwsFormatException,
      );
      expect(
        () => PoseReference.fromJson(
          base()
            ..['angles'] = [
              {'joint': 'leftKnee', 'target': 170, 'tolerance': 20},
              {'joint': 'leftKnee', 'target': 160, 'tolerance': 20},
            ],
        ),
        throwsFormatException,
      );
      expect(
        () => PoseReference.fromJson(base()..['schemaVersion'] = 2),
        throwsFormatException,
      );
    });

    test('toJson 再 fromJson 內容不變', () {
      final r = PoseReference.fromJson(
        base()
          ..['spans'] = [
            {'span': 'stance', 'target': 0.35, 'tolerance': 0.25},
          ],
      );
      final again = PoseReference.fromJson(_json(jsonEncode(r.toJson())));
      expect(again.toJson(), r.toJson());
    });
  });

  group('讀取 assets', () {
    test('讀得到參考姿勢（目前為未審核）', () async {
      final repo = PoseReferenceRepository(_FileBundle());
      final reference = await repo.load('wall-arms-up');
      expect(reference, isNotNull);
      expect(reference?.reviewed, isFalse);
    });

    test('沒有檔案或格式錯誤時回傳 null（只畫骨架，不出提示）', () async {
      final repo = PoseReferenceRepository(
        _FileBundle(overrides: {'assets/poses/references/broken.json': '{'}),
      );
      expect(await repo.load('beach-look-back'), isNull);
      expect(await repo.load('broken'), isNull);
    });
  });

  group('實機錄製工具', () {
    test('從錄到的畫面產生未審核的參考姿勢，角度取中位數', () {
      final recorder = PoseReferenceRecorder();
      for (final shoulder in [146.0, 150.0, 148.0, 30.0, 149.0, 147.0]) {
        recorder.add(
          poseFromAngles(leftShoulder: shoulder, rightShoulder: 148),
        );
      }
      final reference = recorder.build(
        slug: 'wall-arms-up',
        recordedAt: DateTime.utc(2026, 12, 25),
      )!;
      expect(reference.reviewed, isFalse);
      expect(reference.reviewedBy, isNull);
      expect(reference.source, 'device-recording');
      expect(reference.angles, hasLength(8));
      final left = reference.angles.firstWhere(
        (a) => a.joint == CoachJoint.leftShoulder,
      );
      // 中位數不受一個誤判畫面（30 度）影響。
      expect(left.target, closeTo(147.5, 0.01));
      expect(reference.spans.map((s) => s.span), contains(BodySpan.stance));
      expect(reference.landmarks, isNotEmpty);

      // 產出的 JSON 可以直接存成參考檔；審核後改成 reviewed 就會出提示。
      final json = reference.toJson();
      expect(PoseReference.fromJson(_json(jsonEncode(json))).reviewed, isFalse);
      final approved = PoseReference.fromJson(
        _json(jsonEncode(json))
          ..['reviewed'] = true
          ..['reviewedBy'] = 'owner'
          ..['reviewedAt'] = '2026-12-26',
      );
      final coach = PoseCoach(approved);
      var t = DateTime.utc(2026, 12, 25);
      CoachCue? cue;
      for (var i = 0; i < 12; i++) {
        cue = coach.update(
          poseFromAngles(leftShoulder: 148, rightShoulder: 148),
          t,
        );
        t = t.add(const Duration(milliseconds: 33));
      }
      expect(cue, CoachCue.poseMatched);
    });

    test('畫面不足時不產生', () {
      final recorder = PoseReferenceRecorder()..add(poseFromAngles());
      expect(recorder.build(slug: 'x', recordedAt: DateTime.utc(2026)), isNull);
    });
  });
}

/// 從 mobile/ 目錄直接讀檔的 AssetBundle（不經 Flutter 的 asset manifest）。
class _FileBundle extends CachingAssetBundle {
  _FileBundle({this.overrides = const {}});

  final Map<String, String> overrides;

  @override
  Future<ByteData> load(String key) async {
    final override = overrides[key];
    final bytes = override != null
        ? utf8.encode(override)
        : await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }
}
