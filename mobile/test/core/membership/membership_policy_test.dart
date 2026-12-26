import 'package:flutter_test/flutter_test.dart';
import 'package:posego/core/capture/composition_guide_settings.dart';
import 'package:posego/core/membership/membership_policy.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';

import '../../helpers/fake_store_client.dart';

import 'package:posego/core/membership/membership_gate.dart';

void main() {
  final free = freeMembershipGate();
  final member = MembershipGate.member();

  // 8 個一般場景（手勢場景另有自己的閘門規則，見下方）。
  final regularScenes = PoseScene.values.where((s) => s != PoseScene.gesture);

  test('免費姿勢共 84 式：8 個一般場景各 1 人女 4 男 4、2 人前 2 式，加手勢場景前 4 式', () {
    expect(MembershipPolicy.freePoseSlugs, hasLength(84));
    for (final scene in regularScenes) {
      final inScene = PoseCatalog.all.where(
        (p) =>
            p.scene == scene && MembershipPolicy.freePoseSlugs.contains(p.slug),
      );
      expect(
        inScene.where((p) => p.gender == PoseGender.female),
        hasLength(4),
        reason: '${scene.name} 女',
      );
      expect(
        inScene.where((p) => p.gender == PoseGender.male),
        hasLength(4),
        reason: '${scene.name} 男',
      );
      expect(
        inScene.where((p) => p.people == 2),
        hasLength(2),
        reason: '${scene.name} 2 人',
      );
    }
  });

  test('手勢場景前 4 式免費，其餘 12 式會員專屬（不分 2 人、3 人以上）', () {
    final gestures = PoseCatalog.all
        .where((p) => p.scene == PoseScene.gesture)
        .toList();
    expect(gestures, hasLength(16));
    for (var i = 0; i < gestures.length; i++) {
      expect(
        MembershipPolicy.isPoseUnlocked(gestures[i].slug, free),
        i < MembershipPolicy.freeGesturePoses,
        reason: '${gestures[i].slug}（第 ${i + 1} 式）',
      );
      expect(MembershipPolicy.isPoseUnlocked(gestures[i].slug, member), isTrue);
    }
    expect(MembershipPolicy.freeGesturePoses, 4);
    expect(
      MembershipPolicy.isPoseUnlocked('gesture-finger-heart', free),
      isTrue,
    );
    expect(MembershipPolicy.isPoseUnlocked('gesture-ok-hand', free), isTrue);
    expect(
      MembershipPolicy.isPoseUnlocked('gesture-number-2026', free),
      isFalse,
    );
  });

  test('2 人免費的是每個場景依目錄順序的前 2 式，其餘 4 式會員專屬', () {
    for (final scene in regularScenes) {
      final duo = PoseCatalog.all
          .where((p) => p.scene == scene && p.people == 2)
          .toList();
      expect(duo, hasLength(6));
      for (var i = 0; i < duo.length; i++) {
        expect(
          MembershipPolicy.isPoseUnlocked(duo[i].slug, free),
          i < 2,
          reason: '${duo[i].slug}（${scene.name} 第 ${i + 1} 式）',
        );
        expect(MembershipPolicy.isPoseUnlocked(duo[i].slug, member), isTrue);
      }
    }
    expect(
      MembershipPolicy.isPoseUnlocked('beach-duo-hand-walk', free),
      isTrue,
    );
    expect(
      MembershipPolicy.isPoseUnlocked('beach-duo-hat-share', free),
      isFalse,
    );
  });

  test('3 人以上全部會員專屬（手勢場景除外）', () {
    final groups = PoseCatalog.all
        .where((p) => p.people >= 3 && p.scene != PoseScene.gesture)
        .toList();
    expect(groups, hasLength(32));
    for (final pose in groups) {
      expect(
        MembershipPolicy.freePoseSlugs.contains(pose.slug),
        isFalse,
        reason: pose.slug,
      );
      expect(
        MembershipPolicy.isPoseUnlocked(pose.slug, free),
        isFalse,
        reason: pose.slug,
      );
      expect(
        MembershipPolicy.isPoseUnlocked(pose.slug, member),
        isTrue,
        reason: pose.slug,
      );
    }
  });

  test('預設姿勢免費', () {
    expect(
      MembershipPolicy.isPoseUnlocked(PoseCatalog.defaultPoseId, free),
      isTrue,
    );
  });

  test('非免費姿勢只有會員解鎖；不在本機目錄的 slug 視為會員專屬', () {
    final locked = PoseCatalog.all.firstWhere(
      (p) => !MembershipPolicy.freePoseSlugs.contains(p.slug),
    );
    expect(MembershipPolicy.isPoseUnlocked(locked.slug, free), isFalse);
    expect(MembershipPolicy.isPoseUnlocked(locked.slug, member), isTrue);
    expect(MembershipPolicy.isPoseUnlocked('cloud-only-pose', free), isFalse);
  });

  test('clampComposition：非會員只剩關與三分法', () {
    for (final mode in CompositionMode.values) {
      final expected = MembershipPolicy.freeCompositionModes.contains(mode)
          ? mode
          : CompositionMode.thirds;
      expect(MembershipPolicy.clampComposition(mode, free), expected);
      expect(MembershipPolicy.clampComposition(mode, member), mode);
    }
    expect(
      MembershipPolicy.clampComposition(CompositionMode.goldenSpiral, free),
      CompositionMode.thirds,
    );
    expect(
      MembershipPolicy.clampComposition(CompositionMode.off, free),
      CompositionMode.off,
    );
  });
}
