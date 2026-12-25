import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../core/pose/coach/coach_cue.dart';
import '../../core/pose/coach/pose_coach.dart';
import '../../core/pose/coach/pose_frame_points.dart';
import '../../core/pose/coach/pose_reference.dart';
import '../../core/pose/coach/pose_reference_recorder.dart';
import '../../core/pose/pose_estimator.dart';
import 'live_pose_coach_controller.dart';

/// 錄製結果：參考姿勢與錄到的畫面數。
typedef RecordedReference = ({PoseReference reference, int frames});

/// 拍攝畫面「提示區」的狀態：由 [LivePoseOverlay] 每個畫面餵進來，
/// 由 [CoachPromptPanel] 顯示（同時只有一條）。
///
/// - 即時教練暫停或關閉：顯示 #31 的暫停／關閉說明，不出修正提示。
/// - 參考姿勢未經人工審核（或沒有參考檔）：不出修正提示，只畫骨架。
/// - 其餘：[PoseCoach] 比對後的一條提示，或「姿勢到位」。
///
/// 比對在 UI isolate 同步執行（每個畫面十幾個夾角與距離，耗時見
/// test/core/pose_coach_test.dart），不另開 isolate。
class CoachPromptController extends ChangeNotifier {
  CoachPromptController({
    this.tuning = const CoachTuning(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final CoachTuning tuning;
  final DateTime Function() _clock;

  PoseReference? _reference;
  PoseCoach? _coach;
  LiveCoachStatus _status = LiveCoachStatus.inactive;
  CoachCue? _cue;
  bool _disposed = false;
  bool _notifyScheduled = false;

  PoseReferenceRecorder? _recorder;
  Completer<RecordedReference?>? _recording;
  Timer? _recordingTimer;
  String? _recordingSlug;

  /// 即時教練目前的狀態（沿用 [LivePoseCoachController] 的狀態）。
  LiveCoachStatus get status => _status;

  /// 要顯示的修正提示；null 表示提示區不顯示修正提示。
  CoachCue? get cue => _status.isPaused ? null : _cue;

  /// 目前的參考姿勢；未載入或沒有檔案時為 null。
  PoseReference? get reference => _reference;

  /// 這個姿勢會不會出修正提示（參考姿勢存在且經人工審核）。
  bool get coachable => _coach != null;

  /// 是否正在錄製參考姿勢。
  bool get isRecording => _recording != null;

  /// 換參考姿勢。未審核的參考姿勢不建立 [PoseCoach]，因此不會有任何提示。
  void setReference(PoseReference? reference) {
    if (identical(reference, _reference)) return;
    final wasCoachable = coachable;
    _reference = reference;
    _coach = (reference != null && reference.coachable)
        ? PoseCoach(reference, tuning: tuning)
        : null;
    _setCue(null);
    // 能不能出提示改變時也要通知（自動倒數依它判斷能不能用）。
    if (wasCoachable != coachable) _notify();
  }

  /// 即時教練每次更新（新畫面或狀態改變）時呼叫。
  void onLiveCoach({
    required LiveCoachStatus status,
    required PoseFrame? frame,
    required double threshold,
    double? aspectRatio,
  }) {
    if (_disposed) return;
    final statusChanged = status != _status;
    _status = status;
    if (status != LiveCoachStatus.running) {
      // 沒在辨識（含暫停、關閉）：清掉提示與遲滯狀態，下次從頭開始。
      _coach?.reset();
      _cue = null;
      if (statusChanged) _notify();
      return;
    }
    final points = frame == null
        ? null
        : bodyPointsFromFrame(
            frame,
            threshold: threshold,
            aspectRatio: aspectRatio,
          );
    if (points != null) _recorder?.add(points);
    final coach = _coach;
    final cue = coach?.update(points, frame?.timestamp ?? _clock());
    if (cue != _cue) {
      _cue = cue;
      _notify();
    } else if (statusChanged) {
      _notify();
    }
  }

  /// 開發用：錄製 [duration] 內的關鍵點，產生 `reviewed: false` 的參考姿勢。
  ///
  /// 錄到的畫面不足時回傳 null；同時只會有一段錄製，錄製中再呼叫會拿到同一個結果。關鍵點只留在這支手機上（產出的 JSON 由使用者
  /// 自己複製），不上傳。
  Future<RecordedReference?> record({
    required String slug,
    Duration duration = const Duration(seconds: 2),
  }) {
    final existing = _recording;
    if (existing != null) return existing.future;
    final completer = Completer<RecordedReference?>();
    _recording = completer;
    _recordingSlug = slug;
    _recorder = PoseReferenceRecorder();
    _recordingTimer = Timer(duration, _finishRecording);
    return completer.future;
  }

  void _finishRecording() {
    final completer = _recording;
    final recorder = _recorder;
    final slug = _recordingSlug;
    _recording = null;
    _recorder = null;
    _recordingSlug = null;
    _recordingTimer = null;
    if (completer == null || completer.isCompleted) return;
    final reference = recorder == null || slug == null
        ? null
        : recorder.build(slug: slug, recordedAt: _clock());
    completer.complete(
      reference == null
          ? null
          : (reference: reference, frames: recorder!.frameCount),
    );
  }

  void _setCue(CoachCue? cue) {
    if (cue == _cue) return;
    _cue = cue;
    _notify();
  }

  /// 在 build 期間（例如 [LivePoseOverlay] 的 didUpdateWidget 讓狀態改變）
  /// 延到這個 frame 結束再通知，避免在別的 widget build 時標記提示區要重建。
  void _notify() {
    if (_disposed) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks) {
      if (_notifyScheduled) return;
      _notifyScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notifyScheduled = false;
        if (!_disposed) notifyListeners();
      });
      return;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _recordingTimer?.cancel();
    final recording = _recording;
    if (recording != null && !recording.isCompleted) recording.complete(null);
    super.dispose();
  }
}
