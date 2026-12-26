import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import 'pose.dart';
import 'pose_copy_en.dart';
import 'pose_copy_zh.dart';

/// 人數篩選。1 人分女生、男生；2 人、3 人以上各自有姿勢資料（#101）。
enum PeopleFilter {
  soloFemale,
  soloMale,
  duo,
  group;

  String label(AppLocalizations l10n) => switch (this) {
    PeopleFilter.soloFemale => l10n.filterSoloFemale,
    PeopleFilter.soloMale => l10n.filterSoloMale,
    PeopleFilter.duo => l10n.filterDuo,
    PeopleFilter.group => l10n.filterGroup,
  };

  /// 1 人篩選對應的性別；多人篩選回傳 null。
  PoseGender? get gender => switch (this) {
    PeopleFilter.soloFemale => PoseGender.female,
    PeopleFilter.soloMale => PoseGender.male,
    PeopleFilter.duo || PeopleFilter.group => null,
  };

  bool matches(Pose pose) => switch (this) {
    PeopleFilter.soloFemale =>
      pose.people == 1 && pose.gender == PoseGender.female,
    PeopleFilter.soloMale => pose.people == 1 && pose.gender == PoseGender.male,
    PeopleFilter.duo => pose.people == 2,
    PeopleFilter.group => pose.people >= 3,
  };
}

const Object _keep = Object();

/// 首頁與圖鑑共用的篩選條件。每一列都是單選，null 代表「全部」；
/// [query] 是圖鑑的關鍵字搜尋（空字串代表不搜尋）。
@immutable
class PoseFilter {
  const PoseFilter({
    this.people,
    this.scene,
    this.difficulty,
    this.style,
    this.cameraAngle,
    this.query = '',
  });

  /// App 開啟時的預設：1 人・女生、海邊（草稿 B 的「1 人、海邊」）。
  static const initial = PoseFilter(
    people: PeopleFilter.soloFemale,
    scene: PoseScene.beach,
  );

  final PeopleFilter? people;
  final PoseScene? scene;
  final PoseDifficulty? difficulty;
  final PoseStyle? style;
  final CameraAngle? cameraAngle;
  final String query;

  bool get isEmpty =>
      people == null &&
      scene == null &&
      difficulty == null &&
      style == null &&
      cameraAngle == null &&
      query.trim().isEmpty;

  PoseFilter copyWith({
    Object? people = _keep,
    Object? scene = _keep,
    Object? difficulty = _keep,
    Object? style = _keep,
    Object? cameraAngle = _keep,
    String? query,
  }) => PoseFilter(
    people: identical(people, _keep) ? this.people : people as PeopleFilter?,
    scene: identical(scene, _keep) ? this.scene : scene as PoseScene?,
    difficulty: identical(difficulty, _keep)
        ? this.difficulty
        : difficulty as PoseDifficulty?,
    style: identical(style, _keep) ? this.style : style as PoseStyle?,
    cameraAngle: identical(cameraAngle, _keep)
        ? this.cameraAngle
        : cameraAngle as CameraAngle?,
    query: query ?? this.query,
  );

  PoseFilter withPeople(PeopleFilter? value) => copyWith(people: value);

  PoseFilter withScene(PoseScene? value) => copyWith(scene: value);

  PoseFilter withDifficulty(PoseDifficulty? value) =>
      copyWith(difficulty: value);

  PoseFilter withStyle(PoseStyle? value) => copyWith(style: value);

  PoseFilter withCameraAngle(CameraAngle? value) =>
      copyWith(cameraAngle: value);

  PoseFilter withQuery(String value) => copyWith(query: value);

  /// 關鍵字是否出現在姿勢名或說明（繁中與英文文案都比對，不分大小寫）。
  bool _matchesQuery(Pose pose) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    // 本機繁中、英文文案，加上 API 來源帶來的文案（只有繁中）。
    final copies = [
      for (final table in [poseCopyZh, poseCopyEn]) table[pose.slug],
      pose.copy,
    ];
    for (final copy in copies) {
      if (copy == null) continue;
      final haystack = [
        copy.name,
        ...copy.body.all,
        copy.camera,
        copy.framing,
        copy.safety,
      ].join('\n').toLowerCase();
      if (haystack.contains(needle)) return true;
    }
    return false;
  }

  bool matches(Pose pose) =>
      (people == null || people!.matches(pose)) &&
      (scene == null || pose.scene == scene) &&
      (difficulty == null || pose.difficulty == difficulty) &&
      (style == null || pose.style == style) &&
      (cameraAngle == null || pose.cameraAngle == cameraAngle) &&
      _matchesQuery(pose);

  /// 圖鑑：套用全部條件，保留原本的順序。
  List<Pose> apply(Iterable<Pose> poses) => poses.where(matches).toList();

  /// 圖鑑：套用全部條件後依場景分組（依 [PoseScene] 順序，略過空的場景）。
  Map<PoseScene, List<Pose>> groupByScene(Iterable<Pose> poses) {
    final result = <PoseScene, List<Pose>>{};
    for (final scene in PoseScene.values) {
      final inScene = poses.where((p) => p.scene == scene && matches(p));
      if (inScene.isNotEmpty) result[scene] = inScene.toList();
    }
    return result;
  }

  /// 首頁「看全部」的範圍：只看場景與人數，不看難度（首頁沒有難度 chip）。
  ///
  /// 場景選「全部」時涵蓋所有場景。用於貼紙堆說明的式數與「看全部 N 式」。
  List<Pose> homeMatches(Iterable<Pose> poses) => poses
      .where(
        (p) =>
            (people == null || people!.matches(p)) &&
            (scene == null || p.scene == scene),
      )
      .toList();

  /// 首頁貼紙堆：只看場景與人數，不看難度（首頁沒有難度 chip）。
  ///
  /// - 選了 1 人・女生／男生：只取該場景同性別的前 [limit] 式，不混入另一性別
  ///   （owner 2026-12-25 決定，#50）；其餘的由「看全部」進圖鑑看。
  /// - 人數選「全部」：該場景女、男各取一半（見 [preview]）。
  /// - 選了 2 人、3 人以上：該場景依目錄順序的前 [limit] 式（性別 any，不受性別影響）；
  ///   場景選「全部」時每個場景各取第一張。
  /// - 場景選「全部」：依人數條件取前 4 張（每個場景各取第一張）。
  List<Pose> homePile(Iterable<Pose> poses, {int limit = 4}) {
    final selected = people;
    if (selected != null && selected.gender == null) {
      // 2 人、3 人以上：沒有性別，只看人數與場景；場景不限時每個場景各取第一張。
      final pool = poses.where(
        (p) => selected.matches(p) && (scene == null || p.scene == scene),
      );
      if (scene != null) return pool.take(limit).toList();
      final seen = <PoseScene>{};
      return pool.where((p) => seen.add(p.scene)).take(limit).toList();
    }
    final gender = selected?.gender;
    if (scene == null) {
      final pool = gender == null
          ? poses
          : poses.where((p) => p.people == 1 && p.gender == gender);
      final seen = <PoseScene>{};
      return pool.where((p) => seen.add(p.scene)).take(limit).toList();
    }
    final inScene = poses.where((p) => p.scene == scene).toList();
    if (gender == null) return preview(inScene, limit: limit);
    return inScene.where((p) => p.gender == gender).take(limit).toList();
  }

  /// 一組姿勢的預覽（首頁貼紙堆、圖鑑收合時）：同時有女生與男生時各取一半、
  /// 女生在前，避免 catalog 順序（女 20 式在前）讓預覽只看到女生；
  /// 只有單一性別時取前 [limit] 式。不足 [limit] 時用剩下的補滿，順序維持原清單。
  static List<Pose> preview(List<Pose> poses, {int limit = 4}) {
    if (poses.length <= limit) return List.of(poses);
    final female = poses.where((p) => p.gender == PoseGender.female).toList();
    final male = poses.where((p) => p.gender == PoseGender.male).toList();
    if (female.isEmpty || male.isEmpty) return poses.take(limit).toList();
    final half = limit ~/ 2;
    final picked = <Pose>{...female.take(half), ...male.take(limit - half)};
    for (final p in poses) {
      if (picked.length >= limit) break;
      picked.add(p);
    }
    return [
      for (final p in poses)
        if (picked.contains(p)) p,
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is PoseFilter &&
      other.people == people &&
      other.scene == scene &&
      other.difficulty == difficulty &&
      other.style == style &&
      other.cameraAngle == cameraAngle &&
      other.query == query;

  @override
  int get hashCode =>
      Object.hash(people, scene, difficulty, style, cameraAngle, query);

  @override
  String toString() =>
      'PoseFilter(people: $people, scene: $scene, difficulty: $difficulty, '
      'style: $style, cameraAngle: $cameraAngle, query: "$query")';
}

/// 篩選狀態：首頁與圖鑑共用同一份，切換其中一邊另一邊跟著變。
class PoseFilterController extends ChangeNotifier {
  PoseFilterController([PoseFilter initial = PoseFilter.initial])
    : _value = initial;

  PoseFilter _value;

  PoseFilter get value => _value;

  set value(PoseFilter next) {
    if (next == _value) return;
    _value = next;
    notifyListeners();
  }

  void setPeople(PeopleFilter? people) => value = _value.withPeople(people);

  void setScene(PoseScene? scene) => value = _value.withScene(scene);

  void setDifficulty(PoseDifficulty? difficulty) =>
      value = _value.withDifficulty(difficulty);

  void setStyle(PoseStyle? style) => value = _value.withStyle(style);

  void setCameraAngle(CameraAngle? angle) =>
      value = _value.withCameraAngle(angle);

  void setQuery(String query) => value = _value.withQuery(query);

  void clear() => value = const PoseFilter();
}

/// 把 [PoseFilterController] 提供給子樹；依賴它的 widget 在篩選改變時重建。
class PoseFilterScope extends InheritedNotifier<PoseFilterController> {
  const PoseFilterScope({
    super.key,
    required PoseFilterController controller,
    required super.child,
  }) : super(notifier: controller);

  static PoseFilterController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PoseFilterScope>();
    assert(scope != null, '找不到 PoseFilterScope，請在 App 最外層包一層');
    return scope!.notifier!;
  }
}
