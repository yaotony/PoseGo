import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/pose/blazepose_topology.dart';
import 'package:posego/core/pose/person_presence_filter.dart';
import 'package:posego/core/pose/pose_detection_thresholds.dart';
import 'package:posego/core/pose/pose_estimator.dart';

import '../helpers/pose_fakes.dart';

List<PoseLandmark> _person({
  double scale = 1,
  ({double x, double y}) center = (x: 0.5, y: 0.53),
  double visibility = 0.95,
  double? coreVisibility,
  Map<int, double> overrides = const {},
}) => asPoseLandmarks(
  standingPersonRaw(
    scale: scale,
    center: center,
    visibility: visibility,
    coreVisibility: coreVisibility,
    overrides: overrides,
  ),
);

void main() {
  group('門檻常數', () {
    test('預設門檻集中在 pose_detection_thresholds.dart', () {
      const tuning = PersonPresenceTuning();
      expect(tuning.minCoreConfidence, kPersonCoreMinConfidence);
      expect(tuning.boxLandmarkMinConfidence, kPersonBoxLandmarkMinConfidence);
      expect(tuning.minBoxExtent, kPersonMinBoxExtent);
      expect(
        tuning.requiredConsecutiveFrames,
        kPersonRequiredConsecutiveFrames,
      );
      expect(kPersonCoreLandmarks, [
        BlazePose.leftShoulder,
        BlazePose.rightShoulder,
        BlazePose.leftHip,
        BlazePose.rightHip,
      ]);
    });

    test('門檻值落在合理範圍', () {
      for (final value in [
        kPersonCoreMinConfidence,
        kPersonBoxLandmarkMinConfidence,
        kPersonMinBoxExtent,
        kPoseMinDetectionConfidence,
        kPoseMinPresenceConfidence,
        kPoseMinTrackingConfidence,
      ]) {
        expect(value, inInclusiveRange(0, 1));
      }
      // 核心點比單點繪製門檻（0.5）嚴格，否則勉強過模型門檻的誤判會通過。
      expect(kPersonCoreMinConfidence, greaterThan(0.5));
      expect(kPersonRequiredConsecutiveFrames, greaterThan(1));
    });
  });

  group('checkPersonPresence（單一畫面）', () {
    test('正常站在鏡頭前的人形通過', () {
      expect(checkPersonPresence(_person()), PersonPresenceCheck.passed);
    });

    test('站得較遠（人形約佔畫面 0.4）仍通過', () {
      expect(
        checkPersonPresence(_person(scale: 0.5)),
        PersonPresenceCheck.passed,
      );
    });

    test('沒有關鍵點：noPose', () {
      expect(checkPersonPresence(const []), PersonPresenceCheck.noPose);
    });

    test('任一個核心點（雙肩、雙髖）信心不足：weakCore', () {
      for (final index in kPersonCoreLandmarks) {
        expect(
          checkPersonPresence(
            _person(overrides: {index: kPersonCoreMinConfidence - 0.01}),
          ),
          PersonPresenceCheck.weakCore,
          reason: 'index $index',
        );
      }
    });

    test('核心點剛好等於門檻時通過', () {
      expect(
        checkPersonPresence(_person(coreVisibility: kPersonCoreMinConfidence)),
        PersonPresenceCheck.passed,
      );
    });

    test('缺少核心點：weakCore', () {
      final landmarks = _person()
          .where((l) => l.index != BlazePose.leftHip)
          .toList();
      expect(checkPersonPresence(landmarks), PersonPresenceCheck.weakCore);
    });

    test('外框太小的碎片：tooSmall', () {
      // 人形高度約 0.78 × 0.25 ≈ 0.2，小於 kPersonMinBoxExtent。
      expect(
        checkPersonPresence(_person(scale: 0.25, center: (x: 0.85, y: 0.15))),
        PersonPresenceCheck.tooSmall,
      );
    });

    test('外框只算信心值夠的點：四肢都不可信時軀幹太小也濾掉', () {
      final landmarks = _person(
        visibility: 0.2,
        coreVisibility: 0.95,
        scale: 0.6,
      );
      // 只剩雙肩、雙髖可信：外框約 0.28 × 0.6 ≈ 0.17。
      expect(checkPersonPresence(landmarks), PersonPresenceCheck.tooSmall);
    });

    test('實機 #114 的誤判骨架不通過', () {
      expect(
        checkPersonPresence(asPoseLandmarks(paperFalsePositiveRaw())),
        isNot(PersonPresenceCheck.passed),
      );
    });

    test('關閉過濾（off）時任何非空的結果都通過', () {
      expect(
        checkPersonPresence(
          asPoseLandmarks(uniformPose(visibility: 0.1)),
          tuning: PersonPresenceTuning.off,
        ),
        PersonPresenceCheck.passed,
      );
      expect(
        checkPersonPresence(const [], tuning: PersonPresenceTuning.off),
        PersonPresenceCheck.noPose,
      );
    });
  });

  group('PersonPresenceFilter（連續畫面）', () {
    test('只出現單一畫面的人形不顯示；連續 kPersonRequiredConsecutiveFrames 個畫面才通過', () {
      final filter = PersonPresenceFilter();
      final person = _person();
      for (var i = 1; i < kPersonRequiredConsecutiveFrames; i++) {
        expect(filter.accept(person), isFalse, reason: '第 $i 個畫面');
      }
      expect(filter.accept(person), isTrue);
      expect(filter.accept(person), isTrue);
      expect(filter.lastCheck, PersonPresenceCheck.passed);
    });

    test('中途一個畫面不通過：立刻不顯示，並重新累積', () {
      final filter = PersonPresenceFilter();
      final person = _person();
      for (var i = 0; i < kPersonRequiredConsecutiveFrames; i++) {
        filter.accept(person);
      }
      expect(filter.accept(person), isTrue);

      expect(filter.accept(_person(coreVisibility: 0.3)), isFalse);
      expect(filter.lastCheck, PersonPresenceCheck.weakCore);
      expect(filter.streak, 0);

      for (var i = 1; i < kPersonRequiredConsecutiveFrames; i++) {
        expect(filter.accept(person), isFalse);
      }
      expect(filter.accept(person), isTrue);
    });

    test('沒偵測到人的畫面也會中斷累積', () {
      final filter = PersonPresenceFilter();
      final person = _person();
      filter.accept(person);
      expect(filter.accept(const []), isFalse);
      expect(filter.lastCheck, PersonPresenceCheck.noPose);
      expect(filter.streak, 0);
    });

    test('連續的誤判骨架永遠不通過', () {
      final filter = PersonPresenceFilter();
      final paper = asPoseLandmarks(paperFalsePositiveRaw());
      for (var i = 0; i < 30; i++) {
        expect(filter.accept(paper), isFalse);
      }
    });

    test('reset 後重新累積', () {
      final filter = PersonPresenceFilter();
      final person = _person();
      for (var i = 0; i < kPersonRequiredConsecutiveFrames; i++) {
        filter.accept(person);
      }
      filter.reset();
      expect(filter.streak, 0);
      expect(filter.lastCheck, isNull);
      expect(filter.accept(person), isFalse);
    });

    test('關閉過濾（off）時第一個畫面就通過', () {
      final filter = PersonPresenceFilter(PersonPresenceTuning.off);
      expect(filter.accept(asPoseLandmarks(uniformPose())), isTrue);
    });
  });
}
