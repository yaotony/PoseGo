import 'package:flutter_test/flutter_test.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_filter.dart';

void main() {
  const all = PoseCatalog.all;
  List<String> slugs(Iterable<Pose> poses) => poses.map((p) => p.slug).toList();

  group('PoseFilter.apply（圖鑑）', () {
    test('沒有條件時回傳全部 416 式', () {
      expect(const PoseFilter().apply(all), hasLength(416));
    });

    test('1 人・女生只留女生、1 人・男生只留男生，各 160 式', () {
      final female = const PoseFilter(people: PeopleFilter.soloFemale)
          .apply(all);
      final male = const PoseFilter(people: PeopleFilter.soloMale).apply(all);
      expect(female, hasLength(160));
      expect(male, hasLength(160));
      expect(female.every((p) => p.gender == PoseGender.female), isTrue);
      expect(male.every((p) => p.gender == PoseGender.male), isTrue);
    });

    test('2 人 56 式、3 人以上 40 式（含手勢場景各 8 式），性別一律是 any', () {
      final duo = const PoseFilter(people: PeopleFilter.duo).apply(all);
      final group = const PoseFilter(people: PeopleFilter.group).apply(all);
      expect(duo, hasLength(56));
      expect(group, hasLength(40));
      expect(
        duo.every((p) => p.people == 2 && p.gender == PoseGender.any),
        isTrue,
      );
      expect(
        group.every((p) => p.people >= 3 && p.gender == PoseGender.any),
        isTrue,
      );
      for (final scene in PoseScene.values) {
        final gesture = scene == PoseScene.gesture;
        expect(
          duo.where((p) => p.scene == scene),
          hasLength(gesture ? 8 : 6),
          reason: '$scene 2 人',
        );
        expect(
          group.where((p) => p.scene == scene),
          hasLength(gesture ? 8 : 4),
          reason: '$scene 3 人以上',
        );
      }
    });

    test('1 人的性別篩選不會混入多人姿勢，多人篩選不受性別影響', () {
      for (final people in [PeopleFilter.soloFemale, PeopleFilter.soloMale]) {
        expect(
          const PoseFilter()
              .copyWith(people: people)
              .apply(all)
              .every((p) => p.people == 1),
          isTrue,
        );
      }
      // 多人姿勢的性別是 any，用任何 1 人性別都找不到，用多人篩選才找得到。
      for (final p in all.where((p) => p.people > 1)) {
        expect(PeopleFilter.soloFemale.matches(p), isFalse, reason: p.slug);
        expect(PeopleFilter.soloMale.matches(p), isFalse, reason: p.slug);
      }
    });

    test('2 人、3 人以上可以和場景、難度、風格一起篩', () {
      final beachDuo = const PoseFilter(
        people: PeopleFilter.duo,
        scene: PoseScene.beach,
      ).apply(all);
      expect(slugs(beachDuo).first, 'beach-duo-hand-walk');
      expect(beachDuo, hasLength(6));
      final romantic = const PoseFilter(
        people: PeopleFilter.duo,
        style: PoseStyle.romantic,
      ).apply(all);
      expect(romantic, isNotEmpty);
      expect(
        romantic.every((p) => p.people == 2 && p.style == PoseStyle.romantic),
        isTrue,
      );
    });

    test('場景＋性別＋難度可以同時套用', () {
      final result = const PoseFilter(
        people: PeopleFilter.soloMale,
        scene: PoseScene.beach,
        difficulty: PoseDifficulty.mid,
      ).apply(all);
      expect(result, hasLength(5));
      expect(slugs(result).first, 'beach-squat-look');
      expect(
        result.every(
          (p) =>
              p.scene == PoseScene.beach &&
              p.gender == PoseGender.male &&
              p.difficulty == PoseDifficulty.mid,
        ),
        isTrue,
      );
    });

    test('groupByScene 依場景順序分組，略過沒有結果的場景', () {
      final groups = const PoseFilter(difficulty: PoseDifficulty.mid)
          .groupByScene(all);
      expect(groups.keys.toList(), PoseScene.values);
      final cafe = const PoseFilter(
        scene: PoseScene.cafe,
        difficulty: PoseDifficulty.mid,
      ).groupByScene(all);
      expect(cafe.keys.toList(), [PoseScene.cafe]);
      expect(
        groups.values
            .expand((g) => g)
            .every((p) => p.difficulty == PoseDifficulty.mid),
        isTrue,
      );
      final byScene = const PoseFilter().groupByScene(all);
      expect(byScene.keys.toList(), PoseScene.values);
      expect(byScene.keys.last, PoseScene.gesture);
      for (final MapEntry(key: scene, value: poses) in byScene.entries) {
        expect(
          poses,
          hasLength(scene == PoseScene.gesture ? 16 : 50),
          reason: '$scene',
        );
      }
    });
  });

  group('PoseFilter 風格、相機角度與關鍵字', () {
    test('每一式都有風格與相機角度，六種風格與三種角度都有用到', () {
      expect(all.map((p) => p.style).toSet(), PoseStyle.values.toSet());
      expect(all.map((p) => p.cameraAngle).toSet(), CameraAngle.values.toSet());
    });

    test('風格與相機角度各自篩選，並可與場景、性別、難度組合', () {
      final romantic = const PoseFilter(style: PoseStyle.romantic).apply(all);
      expect(romantic, isNotEmpty);
      expect(romantic.every((p) => p.style == PoseStyle.romantic), isTrue);

      final combo = const PoseFilter(
        people: PeopleFilter.soloMale,
        scene: PoseScene.other,
        difficulty: PoseDifficulty.mid,
        style: PoseStyle.editorial,
        cameraAngle: CameraAngle.lowAngle,
      ).apply(all);
      expect(slugs(combo), contains('other-sunset-silhouette'));
      expect(
        combo.every(
          (p) =>
              p.gender == PoseGender.male &&
              p.scene == PoseScene.other &&
              p.difficulty == PoseDifficulty.mid &&
              p.style == PoseStyle.editorial &&
              p.cameraAngle == CameraAngle.lowAngle,
        ),
        isTrue,
      );
    });

    test('關鍵字比對姿勢名與說明，中英文都可以，不分大小寫，前後空白忽略', () {
      expect(slugs(const PoseFilter(query: '海邊回眸').apply(all)), [
        'beach-look-back',
      ]);
      expect(
        const PoseFilter(query: ' SKATEBOARD ').apply(all).map((p) => p.slug),
        contains('other-skateboard'),
      );
      expect(const PoseFilter(query: 'zzzz').apply(all), isEmpty);
      expect(const PoseFilter(query: '  ').apply(all), hasLength(all.length));
      expect(const PoseFilter(query: '  ').isEmpty, isTrue);
    });

    test('controller 設定風格、角度、關鍵字並可清除', () {
      final controller = PoseFilterController();
      addTearDown(controller.dispose);
      controller.setStyle(PoseStyle.playful);
      controller.setCameraAngle(CameraAngle.highAngle);
      controller.setQuery('傘');
      expect(controller.value.style, PoseStyle.playful);
      expect(controller.value.cameraAngle, CameraAngle.highAngle);
      expect(controller.value.query, '傘');
      expect(controller.value.people, PeopleFilter.soloFemale);
      controller.clear();
      expect(controller.value.isEmpty, isTrue);
    });
  });

  group('PoseFilter.homePile（首頁貼紙堆）', () {
    test('1 人・女生＋海邊：女生的前 4 式', () {
      final pile = PoseFilter.initial.homePile(all);
      expect(slugs(pile), [
        'beach-look-back',
        'beach-sit-knees',
        'beach-wave-skirt-lift',
        'beach-hat-hold',
      ]);
    });

    test('切到 1 人・男生：男生的前 4 式，不混入女生', () {
      final pile = PoseFilter.initial
          .withPeople(PeopleFilter.soloMale)
          .homePile(all);
      expect(slugs(pile), [
        'beach-walk-away',
        'beach-squat-look',
        'beach-surfboard-stand',
        'beach-rock-sit',
      ]);
    });

    test('人數不限時取該場景女生前 2 式＋男生前 2 式', () {
      final pile = const PoseFilter(scene: PoseScene.cafe).homePile(all);
      expect(slugs(pile), [
        'cafe-hair-tuck',
        'cafe-cup-window',
        'cafe-chin-rest',
        'cafe-door-lean',
      ]);
    });

    test('首頁不看難度', () {
      final pile = PoseFilter.initial
          .withDifficulty(PoseDifficulty.mid)
          .homePile(all);
      expect(pile, hasLength(4));
      expect(pile.first.difficulty, PoseDifficulty.beginner);
    });

    test('2 人、3 人以上：該場景依目錄順序的前 4 式', () {
      expect(
        slugs(PoseFilter.initial.withPeople(PeopleFilter.duo).homePile(all)),
        [
          'beach-duo-hand-walk',
          'beach-duo-back-sit',
          'beach-duo-hat-share',
          'beach-duo-piggyback-run',
        ],
      );
      expect(
        slugs(PoseFilter.initial.withPeople(PeopleFilter.group).homePile(all)),
        [
          'beach-group-jump-line',
          'beach-group-picnic-cheers',
          'beach-group-family-line',
          'beach-group-sunset-arc',
        ],
      );
    });

    test('2 人換到山：取山的 2 人姿勢，不是海邊的', () {
      final pile = PoseFilter.initial
          .withPeople(PeopleFilter.duo)
          .withScene(PoseScene.mountain)
          .homePile(all);
      expect(pile, hasLength(4));
      expect(
        pile.every((p) => p.scene == PoseScene.mountain && p.people == 2),
        isTrue,
      );
    });

    test('2 人、場景不限：每個場景各取第一張', () {
      final pile = const PoseFilter(people: PeopleFilter.duo).homePile(all);
      expect(pile, hasLength(4));
      expect(pile.every((p) => p.people == 2), isTrue);
      expect(pile.map((p) => p.scene).toSet(), hasLength(4));
    });

    test('場景不限時取所選性別、各場景第一張，共 4 張', () {
      final pile = const PoseFilter(people: PeopleFilter.soloMale)
          .homePile(all);
      expect(pile, hasLength(4));
      expect(pile.every((p) => p.gender == PoseGender.male), isTrue);
      expect(pile.map((p) => p.scene).toSet(), hasLength(4));
    });
  });

  group('PoseFilter.homeMatches（首頁「看全部」的範圍）', () {
    test('場景＋性別：該組 20 式，不看難度', () {
      final matches = PoseFilter.initial
          .withDifficulty(PoseDifficulty.mid)
          .homeMatches(all);
      expect(matches, hasLength(20));
      expect(
        matches.every(
          (p) => p.scene == PoseScene.beach && p.gender == PoseGender.female,
        ),
        isTrue,
      );
    });

    test('場景不限時涵蓋所有場景；人數不限時涵蓋兩個性別', () {
      expect(
        const PoseFilter(people: PeopleFilter.soloMale).homeMatches(all),
        hasLength(160),
      );
      expect(
        const PoseFilter(scene: PoseScene.indoor).homeMatches(all),
        hasLength(50),
      );
      expect(
        const PoseFilter(people: PeopleFilter.duo).homeMatches(all),
        hasLength(56),
      );
      expect(
        const PoseFilter(people: PeopleFilter.group).homeMatches(all),
        hasLength(40),
      );
      expect(
        const PoseFilter(scene: PoseScene.gesture).homeMatches(all),
        hasLength(16),
      );
    });
  });

  group('PoseFilter.preview（貼紙堆與圖鑑收合時的預覽）', () {
    test('兩個性別都有時女、男各半，依原本順序', () {
      final indoor = all.where((p) => p.scene == PoseScene.indoor).toList();
      final preview = PoseFilter.preview(indoor);
      expect(slugs(preview), [
        'indoor-window-light',
        'indoor-sofa-curl',
        'indoor-stair-sit',
        'indoor-doorframe',
      ]);
    });

    test('只有單一性別時取前 4 式；不足 4 式時全部回傳', () {
      final female = all
          .where(
            (p) => p.scene == PoseScene.city && p.gender == PoseGender.female,
          )
          .toList();
      expect(PoseFilter.preview(female), female.take(4).toList());
      expect(PoseFilter.preview(female.take(3).toList()), hasLength(3));
    });

    test('某個性別不足一半時用另一性別補滿', () {
      final beach = all.where((p) => p.scene == PoseScene.beach).toList();
      final mixed = [
        ...beach.where((p) => p.gender == PoseGender.female),
        beach.firstWhere((p) => p.gender == PoseGender.male),
      ];
      final preview = PoseFilter.preview(mixed);
      expect(preview, hasLength(4));
      expect(preview.where((p) => p.gender == PoseGender.male), hasLength(1));
    });
  });

  group('PoseFilterController', () {
    test('改變條件時通知，相同條件不通知', () {
      final controller = PoseFilterController();
      addTearDown(controller.dispose);
      var notified = 0;
      controller.addListener(() => notified++);

      controller.setPeople(PeopleFilter.soloFemale); // 與預設相同
      expect(notified, 0);

      controller.setPeople(PeopleFilter.soloMale);
      controller.setScene(PoseScene.city);
      controller.setDifficulty(PoseDifficulty.beginner);
      expect(notified, 3);
      expect(
        controller.value,
        const PoseFilter(
          people: PeopleFilter.soloMale,
          scene: PoseScene.city,
          difficulty: PoseDifficulty.beginner,
        ),
      );

      controller.clear();
      expect(controller.value.isEmpty, isTrue);
      expect(notified, 4);
    });
  });
}
