import 'package:flutter/foundation.dart';

import 'stats.dart';

/// 測試情境，id 寫進 JSON，label 顯示在畫面與報告。
enum TestScenario {
  normalLight('normal_light', '正常光線'),
  lowLight('low_light', '低光'),
  partialOcclusion('partial_occlusion', '部分遮擋'),
  distance3m('distance_3m', '遠距離 3m'),
  heightVariation('height_variation', '不同身高');

  const TestScenario(this.id, this.label);
  final String id;
  final String label;
}

/// 一個有結果回來的畫面。
@immutable
class FrameSample {
  const FrameSample({
    required this.resultMicros,
    required this.latencyMs,
    this.conversionMs,
    this.inferenceMs,
    required this.detected,
    this.meanConfidenceAll,
    this.meanConfidenceKey,
    this.jointAngleScore,
    this.landmarkDistanceScore,
  });

  /// 結果抵達時間（estimator 的單調時鐘，微秒）。
  final int resultMicros;

  /// 端到端延遲：相機畫面送進 app 到 landmark 回來。
  final double latencyMs;

  /// 相機格式轉換耗時（Android YUV→RGBA；iOS 只有複製）。
  final double? conversionMs;

  /// 開始處理該畫面（轉換完成）到結果回來。
  final double? inferenceMs;

  /// 是否偵測到人。
  final bool detected;

  /// 33 個關鍵點的平均 visibility。
  final double? meanConfidenceAll;

  /// 12 個主要關節的平均 visibility。
  final double? meanConfidenceKey;

  final double? jointAngleScore;
  final double? landmarkDistanceScore;
}

/// 記錄 30 秒的資料並產生 JSON 報告。只保存統計值，不保存影像或原始 landmark。
class SessionRecorder {
  SessionRecorder({required this.startMicros, this.durationSeconds = 30});

  final int startMicros;
  final int durationSeconds;
  final List<FrameSample> _samples = [];
  int cameraFrames = 0;
  int droppedFrames = 0;

  int get endMicros =>
      startMicros + durationSeconds * Duration.microsecondsPerSecond;

  List<FrameSample> get samples => List.unmodifiable(_samples);

  /// 加入一筆結果；回傳 false 表示已超過記錄時間。
  bool add(FrameSample sample) {
    if (sample.resultMicros >= endMicros) return false;
    if (sample.resultMicros >= startMicros) _samples.add(sample);
    return true;
  }

  /// [context] 放裝置、設定、熱狀態等由呼叫端提供的欄位，會原樣合併進報告。
  Map<String, Object?> buildReport({
    required TestScenario scenario,
    required DateTime recordedAtUtc,
    required Map<String, Object?> context,
  }) {
    final perSecond = perSecondCounts(
      _samples.map((s) => s.resultMicros),
      startMicros: startMicros,
      seconds: durationSeconds,
    );
    final detected = _samples.where((s) => s.detected).toList();
    List<double> pick(
      double? Function(FrameSample) f, [
      List<FrameSample>? from,
    ]) => [for (final s in from ?? _samples) ?f(s)];
    return {
      'schemaVersion': 1,
      'recordedAt': recordedAtUtc.toIso8601String(),
      'scenario': {'id': scenario.id, 'label': scenario.label},
      ...context,
      'durationSeconds': durationSeconds,
      'frames': {
        'cameraFrames': cameraFrames,
        'processedFrames': _samples.length,
        'droppedFrames': droppedFrames,
        'detectedFrames': detected.length,
        'detectionRate': _samples.isEmpty
            ? null
            : double.parse(
                (detected.length / _samples.length).toStringAsFixed(3),
              ),
      },
      'fps': {
        'perSecond': perSecond,
        'histogram': fpsHistogram(perSecond),
        ...summarize([for (final n in perSecond) n.toDouble()]),
      },
      'latencyMs': summarize(pick((s) => s.latencyMs)),
      'conversionMs': summarize(pick((s) => s.conversionMs)),
      'inferenceMs': summarize(pick((s) => s.inferenceMs)),
      'confidence': {
        'meanAllLandmarks': summarize(
          pick((s) => s.meanConfidenceAll, detected),
          digits: 3,
        ),
        'meanKeyBodyLandmarks': summarize(
          pick((s) => s.meanConfidenceKey, detected),
          digits: 3,
        ),
      },
      'matching': {
        'jointAngleScore': summarize(pick((s) => s.jointAngleScore, detected)),
        'landmarkDistanceScore': summarize(
          pick((s) => s.landmarkDistanceScore, detected),
        ),
      },
      'privacy': {
        'imagesStored': false,
        'imagesUploaded': false,
        'rawLandmarksStored': false,
      },
    };
  }
}
