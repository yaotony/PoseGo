import 'package:flutter_test/flutter_test.dart';
import 'package:posego/shared/poses/pose.dart';
import 'package:posego/shared/poses/pose_catalog.dart';
import 'package:posego/shared/poses/pose_filter.dart';

void main() {
  const all = PoseCatalog.all;
  List<String> slugs(Iterable<Pose> poses) => poses.map((p) => p.slug).toList();

  group('PoseFilter.apply（圖鑑）', () {
    test('沒有條件時回傳全部 32 式', () {
      expect(const PoseFilter().apply(all), hasLength(32));
    });

    test('1 人・女生只留女生、1 人・男生只留男生，各 16 式', () {
      final female = const PoseFilter(people: PeopleFilter.soloFemale)
          .apply(all);
      final male = const PoseFilter(people: PeopleFilter.soloMale).apply(all);
      expect(female, hasLength(16));
      expect(male, hasLength(16));
      expect(female.every((p) => p.gender == PoseGender.female), isTrue);
      expect(male.every((p) => p.gender == PoseGender.male), isTrue);
    });

    test('2 人、3 人以上目前沒有資料', () {
      expect(const PoseFilter(people: PeopleFilter.duo).apply(all), isEmpty);
      expect(const PoseFilter(people: PeopleFilter.group).apply(all), isEmpty);
    });

    test('場景＋性別＋難度可以同時套用', () {
      final result = const PoseFilter(
        people: PeopleFilter.soloMale,
        scene: PoseScene.beach,
        difficulty: PoseDifficulty.mid,
      ).apply(all);
      expect(slugs(result), ['beach-squat-look']);
    });

    test('groupByScene 依場景順序分組，略過沒有結果的場景', () {
      final groups = const PoseFilter(difficulty: PoseDifficulty.mid)
          .groupByScene(all);
      expect(groups.keys.first, PoseScene.beach);
      expect(groups.containsKey(PoseScene.indoor), isFalse);
      expect(
        groups.values
            .expand((g) => g)
            .every((p) => p.difficulty == PoseDifficulty.mid),
        isTrue,
      );
      final byScene = const PoseFilter().groupByScene(all);
      expect(byScene.keys.toList(), PoseScene.values);
      expect(byScene.values.every((g) => g.length == 4), isTrue);
    });
  });

  group('PoseFilter.homePile（首頁貼紙堆）', () {
    test('1 人・女生＋海邊：女生 2 式在前，接著男生 2 式', () {
      final pile = PoseFilter.initial.homePile(all);
      expect(slugs(pile), [
        'beach-look-back',
        'beach-sit-knees',
        'beach-walk-away',
        'beach-squat-look',
      ]);
    });

    test('切到 1 人・男生：男生 2 式在前', () {
      final pile = PoseFilter.initial
          .withPeople(PeopleFilter.soloMale)
          .homePile(all);
      expect(slugs(pile), [
        'beach-walk-away',
        'beach-squat-look',
        'beach-look-back',
        'beach-sit-knees',
      ]);
    });

    test('人數不限時依 catalog 順序取該場景 4 式', () {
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
    });

    test('2 人以上回傳空清單', () {
      expect(
        PoseFilter.initial.withPeople(PeopleFilter.duo).homePile(all),
        isEmpty,
      );
    });

    test('場景不限時取所選性別、各場景第一張，共 4 張', () {
      final pile = const PoseFilter(people: PeopleFilter.soloMale)
          .homePile(all);
      expect(pile, hasLength(4));
      expect(pile.every((p) => p.gender == PoseGender.male), isTrue);
      expect(pile.map((p) => p.scene).toSet(), hasLength(4));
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
