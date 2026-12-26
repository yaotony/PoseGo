import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/pose/pose_estimator.dart';

/// 即時教練的狀態。
enum LiveCoachStatus {
  /// 相機還沒開或 App 在背景，沒有在辨識。
  inactive,

  /// 正在載入模型。
  starting,

  /// 辨識中。
  running,

  /// 使用者在「我的」關掉了即時教練。
  off,

  /// 模型載入失敗、裝置不支援或執行中出錯：即時教練暫停，拍照照常。
  unavailable,

  /// 處理速度低於門檻（docs/BUILD_MATRIX.md 的 C 級）：即時教練暫停，拍照照常。
  tooSlow;

  /// 是否要顯示「即時教練暫停」提示。
  bool get isPaused => this == unavailable || this == tooSlow;
}

/// 低於這個每秒處理畫面數就停用即時教練（docs/AI_SPIKE_REPORT.md §4.3 的
/// C 級門檻，待實機量測確認）。
const double kLiveCoachMinFps = 8;

/// 管理拍攝畫面的即時教練：依相機與設定啟停 [PoseEstimator]、保留最新骨架、
/// 量測處理速度並在失敗或太慢時降級。
///
/// 降級（[LiveCoachStatus.unavailable]／[LiveCoachStatus.tooSlow]）在這個 controller
/// 存活期間不會自動恢復，下次進入拍攝畫面再試；任何狀態下都不影響預覽與快門。
class LivePoseCoachController extends ChangeNotifier {
  LivePoseCoachController({
    required this.estimator,
    required this.enabled,
    this.tick = const Duration(seconds: 1),
    this.warmUpTicks = 3,
    this.windowTicks = 5,
    this.minFps = kLiveCoachMinFps,
  }) {
    _subscription = estimator.frames.listen(_onFrame, onError: _onError);
    enabled.addListener(_update);
    _update();
  }

  final PoseEstimator estimator;
  final ValueListenable<bool> enabled;

  /// 量測處理速度的取樣間隔。
  final Duration tick;

  /// 開始後先忽略幾個取樣（模型暖機、相機對焦）。
  final int warmUpTicks;

  /// 用最近幾個取樣的平均判斷是否太慢。
  final int windowTicks;
  final double minFps;

  late final StreamSubscription<PoseFrame> _subscription;
  LiveCoachStatus _status = LiveCoachStatus.inactive;
  PoseFrame? _frame;
  bool _active = false;
  bool _disposed = false;
  Timer? _ticker;
  int _framesThisTick = 0;
  int _ticks = 0;
  final List<int> _window = [];

  /// 每次開始或停止加一，讓較晚完成的舊 [_start] 知道自己已過期。
  int _generation = 0;

  LiveCoachStatus get status => _status;

  /// 最近一個偵測到人的畫面；沒偵測到人或沒在辨識時為 null。
  PoseFrame? get frame => _frame;

  /// 相機是否已開且 App 在前景。
  void setActive(bool active) {
    if (_active == active) return;
    _active = active;
    _update();
  }

  bool get _wanted =>
      _active && enabled.value && !_status.isPaused && !_disposed;

  void _update() {
    if (_disposed) return;
    if (!enabled.value) {
      if (_status != LiveCoachStatus.off) {
        _halt(LiveCoachStatus.off);
      }
      return;
    }
    if (_status == LiveCoachStatus.off) _set(LiveCoachStatus.inactive);
    if (_status.isPaused) return;
    if (_wanted) {
      if (_status == LiveCoachStatus.inactive) unawaited(_start());
    } else if (_status == LiveCoachStatus.running ||
        _status == LiveCoachStatus.starting) {
      _halt(LiveCoachStatus.inactive);
    }
  }

  Future<void> _start() async {
    final generation = ++_generation;
    _set(LiveCoachStatus.starting);
    _framesThisTick = 0;
    _ticks = 0;
    _window.clear();
    try {
      await estimator.start();
    } catch (_) {
      if (!_disposed && generation == _generation) {
        _halt(LiveCoachStatus.unavailable);
      }
      return;
    }
    if (_disposed) {
      unawaited(_stopEstimator());
      return;
    }
    if (generation != _generation) {
      // 載入期間被關掉或進背景（狀態已由 _halt 設定）；沒有較新的開始時補停 estimator。
      if (_status != LiveCoachStatus.starting &&
          _status != LiveCoachStatus.running) {
        unawaited(_stopEstimator());
      }
      return;
    }
    _set(LiveCoachStatus.running);
    _ticker = Timer.periodic(tick, (_) => _onTick());
  }

  void _onFrame(PoseFrame frame) {
    if (_disposed) return;
    if (_status != LiveCoachStatus.running &&
        _status != LiveCoachStatus.starting) {
      return;
    }
    _framesThisTick++;
    _frame = frame.landmarks.isEmpty ? null : frame;
    notifyListeners();
  }

  void _onError(Object error) {
    if (_disposed) return;
    _halt(LiveCoachStatus.unavailable);
  }

  void _onTick() {
    if (_status != LiveCoachStatus.running) return;
    final count = _framesThisTick;
    _framesThisTick = 0;
    _ticks++;
    if (_ticks <= warmUpTicks) return;
    _window.add(count);
    if (_window.length > windowTicks) _window.removeAt(0);
    if (_window.length < windowTicks) return;
    final seconds = tick.inMicroseconds / Duration.microsecondsPerSecond;
    final fps = _window.reduce((a, b) => a + b) / (_window.length * seconds);
    if (fps < minFps) _halt(LiveCoachStatus.tooSlow);
  }

  /// 停止辨識並切到 [next]。
  void _halt(LiveCoachStatus next) {
    _generation++;
    _ticker?.cancel();
    _ticker = null;
    _frame = null;
    final wasRunning =
        _status == LiveCoachStatus.running ||
        _status == LiveCoachStatus.starting;
    _set(next);
    if (wasRunning || next.isPaused) unawaited(_stopEstimator());
  }

  Future<void> _stopEstimator() async {
    try {
      await estimator.stop();
    } catch (_) {
      // 停止失敗不影響拍照。
    }
  }

  void _set(LiveCoachStatus status) {
    if (_status == status) return;
    _status = status;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _ticker?.cancel();
    enabled.removeListener(_update);
    unawaited(_subscription.cancel());
    final wasRunning =
        _status == LiveCoachStatus.running ||
        _status == LiveCoachStatus.starting;
    _disposed = true;
    if (wasRunning) unawaited(_stopEstimator());
    super.dispose();
  }
}
