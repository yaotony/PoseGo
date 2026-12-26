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

  test('免費姿勢共 64 式，每個場景女 4 男 4', () {
    expect(MembershipPolicy.freePoseSlugs, hasLength(64));
    for (final scene in PoseScene.values) {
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
