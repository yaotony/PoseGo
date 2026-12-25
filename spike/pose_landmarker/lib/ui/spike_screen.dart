import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart' show Delegate;

import '../core/pose/pose_estimator.dart';
import '../device/device_metrics.dart';
import '../matching/pose_matching.dart';
import '../matching/reference_poses.dart';
import '../metrics/report_store.dart';
import '../metrics/session_report.dart';
import '../metrics/stats.dart';
import '../pose/mediapipe_pose_estimator.dart';
import 'landmark_painter.dart';

const String _appVersion = '0.1.0+1';
const String _mediapipeVisionVersion = '0.7.0';
const ResolutionPreset _resolutionPreset = ResolutionPreset.medium;
const int _recordSeconds = 30;
const int _countdownSeconds = 5;

String get _buildMode =>
    kReleaseMode ? 'release' : (kProfileMode ? 'profile' : 'debug');

class SpikeScreen extends StatefulWidget {
  const SpikeScreen({super.key});

  @override
  State<SpikeScreen> createState() => _SpikeScreenState();
}

class _SpikeScreenState extends State<SpikeScreen> with WidgetsBindingObserver {
  final DeviceMetrics _device = const DeviceMetrics();
  final ReportStore _store = const ReportStore();
  final TextEditingController _heightController = TextEditingController();

  CameraController? _camera;
  MediaPipePoseEstimator? _estimator;
  StreamSubscription<PoseSample>? _sampleSub;
  String? _error;
  String? _selfTest;
  bool _starting = false;

  // 設定
  CameraLensDirection _lens = CameraLensDirection.back;
  PoseModelVariant _variant = PoseModelVariant.lite;
  Delegate _delegate = Delegate.cpu;
  TestScenario _scenario = TestScenario.normalLight;
  ReferencePose _reference = standingArmsDown;
  bool _useCountdown = true;

  // 即時數值
  PoseFrame? _lastFrame;
  final List<int> _recentResultMicros = [];
  final List<double> _recentLatency = [];
  double? _keyConfidence;
  MatchResult? _angle;
  MatchResult? _distance;

  // 記錄
  SessionRecorder? _recorder;
  int _recordStartCameraFrames = 0;
  int _recordStartDropped = 0;
  Map<String, Object?> _snapshotStart = const {};
  int? _countdown;
  Timer? _timer;
  double _recordProgress = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_startPipeline());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _heightController.dispose();
    unawaited(_stopPipeline());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _cancelRecording();
      unawaited(_stopPipeline());
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      unawaited(_startPipeline());
    }
  }

  Future<void> _startPipeline() async {
    if (_starting) return;
    _starting = true;
    setState(() => _error = null);
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('找不到相機');
      final description = cameras.firstWhere(
        (c) => c.lensDirection == _lens,
        orElse: () => cameras.first,
      );
      final camera = CameraController(
        description,
        _resolutionPreset,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );
      await camera.initialize();
      final estimator = MediaPipePoseEstimator(
        camera: camera,
        platform: defaultTargetPlatform,
        variant: _variant,
        delegate: _delegate,
      );
      _sampleSub = estimator.samples.listen(
        _onSample,
        onError: _onPipelineError,
      );
      if (!mounted) {
        await estimator.dispose();
        await camera.dispose();
        return;
      }
      setState(() {
        _camera = camera;
        _estimator = estimator;
      });
      await estimator.start();
      if (mounted) setState(() {});
    } catch (error) {
      _onPipelineError(error);
    } finally {
      _starting = false;
    }
  }

  Future<void> _stopPipeline() async {
    final estimator = _estimator;
    final camera = _camera;
    _estimator = null;
    _camera = null;
    await _sampleSub?.cancel();
    _sampleSub = null;
    await estimator?.dispose();
    await camera?.dispose();
    _recentResultMicros.clear();
    _recentLatency.clear();
    _lastFrame = null;
  }

  Future<void> _restartPipeline() async {
    _cancelRecording();
    await _stopPipeline();
    if (mounted) setState(() {});
    await _startPipeline();
  }

  void _onPipelineError(Object error) {
    final message = switch (error) {
      CameraException(:final code, :final description) =>
        code.contains('AccessDenied')
            ? '沒有相機權限。請到系統設定開啟 PoseGo Spike 的相機權限。'
            : '相機錯誤：$code ${description ?? ''}',
      _ => '$error',
    };
    if (mounted) setState(() => _error = message);
  }

  void _onSample(PoseSample sample) {
    final estimator = _estimator;
    if (estimator == null) return;
    final now = sample.resultMicros;
    _recentResultMicros
      ..add(now)
      ..removeWhere((t) => now - t > Duration.microsecondsPerSecond);
    _recentLatency.add(sample.latencyMs);
    if (_recentLatency.length > 30) _recentLatency.removeAt(0);

    final frame = sample.frame;
    MatchResult? angle;
    MatchResult? distance;
    double? keyConfidence;
    double? allConfidence;
    if (frame != null) {
      final size = estimator.uprightFrameSize;
      final aspect = size == null ? 1.0 : size.$1 / size.$2;
      final threshold = estimator.confidenceThreshold;
      angle = jointAngleScore(
        frame.landmarks,
        _reference.landmarks,
        candidateAspectRatio: aspect,
        referenceAspectRatio: ReferencePose.aspectRatio,
        confidenceThreshold: threshold,
      );
      distance = landmarkDistanceScore(
        frame.landmarks,
        _reference.landmarks,
        candidateAspectRatio: aspect,
        referenceAspectRatio: ReferencePose.aspectRatio,
        confidenceThreshold: threshold,
      );
      keyConfidence = meanKeyConfidence(frame.landmarks);
      allConfidence = meanConfidence(frame.landmarks);
    }

    final recorder = _recorder;
    if (recorder != null) {
      final stillRecording = recorder.add(
        FrameSample(
          resultMicros: now,
          latencyMs: sample.latencyMs,
          conversionMs: sample.conversionMs,
          inferenceMs: sample.inferenceMs,
          detected: frame != null,
          meanConfidenceAll: allConfidence,
          meanConfidenceKey: keyConfidence,
          jointAngleScore: angle?.score,
          landmarkDistanceScore: distance?.score,
        ),
      );
      if (!stillRecording) unawaited(_finishRecording());
    }

    setState(() {
      _lastFrame = frame;
      _angle = angle;
      _distance = distance;
      _keyConfidence = keyConfidence;
    });
  }

  Future<void> _runSelfTest() async {
    setState(() => _selfTest = '檢查中…');
    String message;
    try {
      message = await mediaPipeSelfTest(_variant, delegate: _delegate);
    } catch (error) {
      message = '自我檢查失敗：$error';
    }
    debugPrint('[posego_spike] $message');
    if (mounted) setState(() => _selfTest = message);
  }

  // ---- 記錄 ----

  void _onRecordPressed() {
    if (_estimator == null || _recorder != null || _countdown != null) return;
    if (!_useCountdown) {
      unawaited(_beginRecording());
      return;
    }
    setState(() => _countdown = _countdownSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final next = (_countdown ?? 1) - 1;
      if (next <= 0) {
        timer.cancel();
        setState(() => _countdown = null);
        unawaited(_beginRecording());
      } else {
        setState(() => _countdown = next);
      }
    });
  }

  Future<void> _beginRecording() async {
    final estimator = _estimator;
    if (estimator == null) return;
    _snapshotStart = await _device.snapshot();
    _recordStartCameraFrames = estimator.cameraFrames;
    _recordStartDropped = estimator.droppedFrames;
    final start = estimator.nowMicros;
    setState(() {
      _recorder = SessionRecorder(
        startMicros: start,
        durationSeconds: _recordSeconds,
      );
      _recordProgress = 0;
    });
    _timer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      final elapsed = estimator.nowMicros - start;
      final progress =
          elapsed / (_recordSeconds * Duration.microsecondsPerSecond);
      if (progress >= 1) {
        timer.cancel();
        unawaited(_finishRecording());
      } else if (mounted) {
        setState(() => _recordProgress = progress);
      }
    });
  }

  void _cancelRecording() {
    _timer?.cancel();
    _timer = null;
    _recorder = null;
    _countdown = null;
  }

  Future<void> _finishRecording() async {
    final recorder = _recorder;
    final estimator = _estimator;
    if (recorder == null || estimator == null) return;
    _recorder = null;
    _timer?.cancel();
    recorder
      ..cameraFrames = estimator.cameraFrames - _recordStartCameraFrames
      ..droppedFrames = estimator.droppedFrames - _recordStartDropped;
    final snapshotEnd = await _device.snapshot();
    final info = await _device.deviceInfo();
    final recordedAt = DateTime.now().toUtc();
    final wallMs = (estimator.nowMicros - recorder.startMicros) / 1000;
    final cpuStart = _snapshotStart['processCpuMs'];
    final cpuEnd = snapshotEnd['processCpuMs'];
    final cpuMs = cpuStart is num && cpuEnd is num ? cpuEnd - cpuStart : null;
    final size = estimator.uprightFrameSize;
    final heightCm = int.tryParse(_heightController.text.trim());

    final report = recorder.buildReport(
      scenario: _scenario,
      recordedAtUtc: recordedAt,
      context: {
        'app': {
          'package': 'posego_pose_spike',
          'version': _appVersion,
          'buildMode': _buildMode,
        },
        'device': info,
        'config': {
          'library': 'mediapipe_vision $_mediapipeVisionVersion',
          'mediapipeRuntime': estimator.runtimeVersion,
          'model': _variant.id,
          'delegateRequested': _delegate.name,
          'delegateActive': estimator.activeDelegate?.name,
          'delegateFallbackReason': estimator.delegateFallbackReason,
          'camera': _lens.name,
          'resolutionPreset': _resolutionPreset.name,
          'frameWidth': size?.$1,
          'frameHeight': size?.$2,
          'rotationDegrees': estimator.lastRotationDegrees,
          'numPoses': 1,
          'minPoseDetectionConfidence': 0.5,
          'minPosePresenceConfidence': 0.5,
          'minTrackingConfidence': 0.5,
          'confidenceThreshold': estimator.confidenceThreshold,
          'referencePose': _reference.id,
        },
        'subject': {'heightCm': heightCm},
        'thermal': {
          'start': _snapshotStart['thermalState'],
          'end': snapshotEnd['thermalState'],
          'headroom30sStart': _snapshotStart['thermalHeadroom30s'],
          'headroom30sEnd': snapshotEnd['thermalHeadroom30s'],
        },
        'battery': {
          'startLevel': _snapshotStart['batteryLevel'],
          'endLevel': snapshotEnd['batteryLevel'],
          'charging': snapshotEnd['charging'],
          'lowPowerMode': snapshotEnd['lowPowerMode'],
        },
        'cpu': {
          'processCpuMs': cpuMs == null
              ? null
              : double.parse(cpuMs.toStringAsFixed(1)),
          'wallMs': double.parse(wallMs.toStringAsFixed(1)),
          'avgPercentOfOneCore': cpuMs == null
              ? null
              : double.parse((cpuMs / wallMs * 100).toStringAsFixed(1)),
        },
      },
    );
    final file = await _store.save(
      report,
      fileName: reportFileName(
        platform: defaultTargetPlatform.name,
        scenarioId: _scenario.id,
        recordedAtUtc: recordedAt,
      ),
    );
    if (!mounted) return;
    setState(() => _recordProgress = 0);
    final latency = report['latencyMs'] as Map<String, Object?>;
    final fps = report['fps'] as Map<String, Object?>;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(
          '已存 ${_scenario.label}：FPS 中位數 ${fps['p50']}、'
          '延遲 p50 ${latency['p50']} ms／p95 ${latency['p95']} ms',
        ),
        action: SnackBarAction(
          label: '分享',
          onPressed: () => unawaited(_store.share([file])),
        ),
      ),
    );
  }

  Future<void> _shareAll(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final files = await _store.list();
    if (!mounted) return;
    if (files.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('還沒有記錄檔')));
      return;
    }
    await _store.share(files, origin: origin);
  }

  // ---- 畫面 ----

  @override
  Widget build(BuildContext context) {
    final recording = _recorder != null || _countdown != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('PoseGo AI spike'),
        actions: [
          Builder(
            builder: (buttonContext) => IconButton(
              tooltip: '匯出全部記錄',
              icon: const Icon(Icons.ios_share),
              onPressed: () => unawaited(_shareAll(buttonContext)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_buildMode == 'debug')
              const _Banner('Debug build：數據不可用於報告，量測請用 release build。'),
            Expanded(child: _preview()),
            _scorePanel(),
            const Divider(height: 1),
            Expanded(child: _controls(recording)),
          ],
        ),
      ),
    );
  }

  Widget _preview() {
    final camera = _camera;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => unawaited(_restartPipeline()),
                child: const Text('重試'),
              ),
            ],
          ),
        ),
      );
    }
    if (camera == null || !camera.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    final estimator = _estimator;
    final fps = _recentResultMicros.length;
    final latency = mean(_recentLatency);
    return Center(
      child: Stack(
        children: [
          CameraPreview(
            camera,
            child: CustomPaint(
              painter: LandmarkPainter(
                frame: _lastFrame,
                threshold: estimator?.confidenceThreshold ?? 0.5,
              ),
            ),
          ),
          Positioned(
            left: 8,
            top: 8,
            child: _Hud(
              lines: [
                'FPS $fps',
                '延遲 ${latency?.toStringAsFixed(0) ?? '—'} ms（近 30 筆平均）',
                '信心值 ${_keyConfidence?.toStringAsFixed(2) ?? '—'}（12 個主要關節）',
                _lastFrame == null ? '未偵測到人' : '偵測中',
                '${_variant.id}／${estimator?.activeDelegate?.name ?? _delegate.name}'
                    '${estimator?.delegateFallbackReason == null ? '' : '（GPU 退回 CPU）'}',
              ],
            ),
          ),
          if (_countdown != null)
            Positioned.fill(
              child: Center(
                child: Text(
                  '$_countdown',
                  style: const TextStyle(fontSize: 96, color: Colors.white),
                ),
              ),
            ),
          if (_recorder != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                value: _recordProgress,
                minHeight: 6,
              ),
            ),
        ],
      ),
    );
  }

  Widget _scorePanel() {
    String fmt(MatchResult? r) => r?.score?.toStringAsFixed(0) ?? '—';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: DropdownButton<ReferencePose>(
              isExpanded: true,
              value: _reference,
              items: [
                for (final p in referencePoses)
                  DropdownMenuItem(value: p, child: Text('參考：${p.label}')),
              ],
              onChanged: (p) => setState(() => _reference = p ?? _reference),
            ),
          ),
          const SizedBox(width: 12),
          _Score(label: '角度比對', value: fmt(_angle)),
          const SizedBox(width: 12),
          _Score(label: '距離比對', value: fmt(_distance)),
        ],
      ),
    );
  }

  Widget _controls(bool recording) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        Row(
          children: [
            const Text('情境'),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButton<TestScenario>(
                isExpanded: true,
                value: _scenario,
                items: [
                  for (final s in TestScenario.values)
                    DropdownMenuItem(value: s, child: Text(s.label)),
                ],
                onChanged: recording
                    ? null
                    : (s) => setState(() => _scenario = s ?? _scenario),
              ),
            ),
          ],
        ),
        Row(
          children: [
            const Text('受測者身高'),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _heightController,
                enabled: !recording,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  hintText: '公分，選填（「不同身高」情境請填）',
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<PoseModelVariant>(
              segments: [
                for (final v in PoseModelVariant.values)
                  ButtonSegment(value: v, label: Text(v.id)),
              ],
              selected: {_variant},
              onSelectionChanged: recording
                  ? null
                  : (s) {
                      setState(() => _variant = s.first);
                      unawaited(_restartPipeline());
                    },
            ),
            SegmentedButton<Delegate>(
              segments: const [
                ButtonSegment(value: Delegate.cpu, label: Text('CPU')),
                ButtonSegment(value: Delegate.gpu, label: Text('GPU')),
              ],
              selected: {_delegate},
              onSelectionChanged: recording
                  ? null
                  : (s) {
                      setState(() => _delegate = s.first);
                      unawaited(_restartPipeline());
                    },
            ),
            IconButton(
              tooltip: '切換前／後鏡頭',
              icon: const Icon(Icons.cameraswitch),
              onPressed: recording
                  ? null
                  : () {
                      setState(() {
                        _lens = _lens == CameraLensDirection.back
                            ? CameraLensDirection.front
                            : CameraLensDirection.back;
                      });
                      unawaited(_restartPipeline());
                    },
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('按下後倒數 5 秒才開始'),
          value: _useCountdown,
          onChanged: recording
              ? null
              : (v) => setState(() => _useCountdown = v),
        ),
        FilledButton.icon(
          onPressed: recording || _estimator == null ? null : _onRecordPressed,
          icon: const Icon(Icons.fiber_manual_record),
          label: Text(
            _recorder != null
                ? '記錄中…'
                : (_countdown != null
                      ? '倒數 $_countdown'
                      : '記錄 $_recordSeconds 秒'),
          ),
        ),
        if (recording)
          TextButton(
            onPressed: () => setState(_cancelRecording),
            child: const Text('取消這次記錄'),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: recording ? null : () => unawaited(_runSelfTest()),
          child: const Text('MediaPipe 自我檢查（不用相機）'),
        ),
        if (_selfTest != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(_selfTest!, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.lines});
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in lines)
              Text(
                line,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(value, style: Theme.of(context).textTheme.headlineSmall),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.errorContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
      ),
    );
  }
}
