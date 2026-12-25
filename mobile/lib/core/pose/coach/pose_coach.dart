import 'coach_cue.dart';
import 'pose_matcher.dart';
import 'pose_reference.dart';

/// [PoseCoach] 的穩定化參數。數字是開發期的起點，待實機量測後調整。
class CoachTuning {
  const CoachTuning({
    this.confirm = const Duration(milliseconds: 250),
    this.switchRatio = 1.5,
    this.resolveScale = 0.85,
    this.leaveMatchedScale = 1.3,
    this.mirrorMargin = 0.2,
    this.minVisibleFraction = 0.6,
  });

  /// 新提示要連續出現這麼久才換上去，避免一兩個畫面的雜訊造成閃爍。
  /// 加上一個畫面的辨識時間，回饋延遲仍低於 500 ms 的目標。
  final Duration confirm;

  /// 正在顯示的提示還沒做到時，別項的偏差要大於它的這個倍數才換成別項。
  final double switchRatio;

  /// 正在顯示的那一項，偏差要回到「容差 × 這個比例」以內才算做到（遲滯下緣）。
  final double resolveScale;

  /// 「姿勢到位」之後，任一項偏差超過「容差 × 這個比例」才離開到位（遲滯上緣）。
  final double leaveMatchedScale;

  /// 左右對應要換邊時，另一邊的平均偏差要比目前少這個比例以上。
  final double mirrorMargin;

  /// 量得到的檢查比例低於這個值時提示「讓全身進到畫面裡」。
  final double minVisibleFraction;
}

/// 即時教練：每個畫面比對一次參考姿勢，輸出「現在這一步」的一條提示。
///
/// - 只挑偏差最大（以容差為單位）的一項，同時只有一條提示。
/// - 遲滯：正在顯示的項目要做到容差的 [CoachTuning.resolveScale] 以內才換下一項；
///   別項要明顯更嚴重（[CoachTuning.switchRatio]）才插隊；到位後要偏差明顯變大
///   （[CoachTuning.leaveMatchedScale]）才退出到位；任何新提示都要穩定
///   [CoachTuning.confirm] 才顯示。
/// - 左右鏡像：同時試原本與左右相反的對應，取較像的一種，並有 [CoachTuning.mirrorMargin]
///   的黏著，避免提示在「左手」「右手」之間跳動。
///
/// 只用在 [PoseReference.coachable] 的參考姿勢上；計算量是十幾個夾角與距離，
/// 在 UI isolate 同步執行即可（見 test/core/pose_coach_test.dart 的耗時量測）。
class PoseCoach {
  PoseCoach(this.reference, {this.tuning = const CoachTuning()})
    : _matcher = PoseMatcher(reference);

  final PoseReference reference;
  final CoachTuning tuning;
  final PoseMatcher _matcher;

  CoachCue? _displayed;
  CoachCue? _pending;
  DateTime? _pendingSince;
  bool? _mirrored;

  /// 目前顯示的提示；null 表示不顯示（沒偵測到人或剛開始）。
  CoachCue? get cue => _displayed;

  /// 目前是否以左右相反的方式比對（尚未決定時為 null）。
  bool? get mirrored => _mirrored;

  /// 清除所有狀態（換姿勢、教練暫停後重新開始時呼叫）。
  void reset() {
    _displayed = null;
    _pending = null;
    _pendingSince = null;
    _mirrored = null;
  }

  /// 餵進一個畫面的關鍵點（沒偵測到人時傳 null），回傳要顯示的提示。
  CoachCue? update(BodyPoints? points, DateTime timestamp) {
    final candidate = points == null ? null : _candidate(points);
    if (candidate == _displayed) {
      _pending = null;
      _pendingSince = null;
      return _displayed;
    }
    if (candidate != _pending || _pendingSince == null) {
      _pending = candidate;
      _pendingSince = timestamp;
    }
    if (timestamp.difference(_pendingSince!) >= tuning.confirm) {
      _displayed = candidate;
      _pending = null;
      _pendingSince = null;
    }
    return _displayed;
  }

  /// 這個畫面「應該」顯示的提示（未經時間穩定）。
  CoachCue _candidate(BodyPoints points) {
    final eval = _chooseMapping(points);
    if (eval.visibleFraction < tuning.minVisibleFraction) {
      return CoachCue.stepIntoFrame;
    }
    final displayed = _displayed;
    final matched = displayed == CoachCue.poseMatched;
    CheckReading? worst;
    CheckReading? current;
    for (final reading in eval.readings) {
      final isCurrent = !matched && reading.cue == displayed;
      // 遲滯：到位後用較寬的門檻；正在提示的那一項用較嚴的門檻。
      final scale = matched
          ? tuning.leaveMatchedScale
          : (isCurrent ? tuning.resolveScale : 1.0);
      if (reading.excess(scale) <= 0) continue;
      if (isCurrent) current = reading;
      if (worst == null || reading.excess() > worst.excess()) worst = reading;
    }
    if (worst == null) {
      return eval.missingCount == 0
          ? CoachCue.poseMatched
          : CoachCue.stepIntoFrame;
    }
    if (current != null &&
        worst.excess() < current.excess() * tuning.switchRatio) {
      return current.cue;
    }
    return worst.cue;
  }

  MatchEvaluation _chooseMapping(BodyPoints points) {
    final direct = _matcher.evaluate(points);
    if (!reference.mirrorable) {
      _mirrored = false;
      return direct;
    }
    final mirror = _matcher.evaluate(points, mirrored: true);
    // 量得到的項目比較多的那一種優先；一樣多時比平均偏差。
    if (direct.readings.length != mirror.readings.length) {
      final useMirror = mirror.readings.length > direct.readings.length;
      _mirrored = useMirror;
      return useMirror ? mirror : direct;
    }
    final previous = _mirrored;
    final bool useMirror;
    if (previous == null) {
      useMirror = mirror.cost < direct.cost;
    } else {
      final (kept, other) = previous ? (mirror, direct) : (direct, mirror);
      final switchSides = other.cost < kept.cost * (1 - tuning.mirrorMargin);
      useMirror = switchSides ? !previous : previous;
    }
    _mirrored = useMirror;
    return useMirror ? mirror : direct;
  }
}
