import 'package:flutter_test/flutter_test.dart';
import 'package:posego_pose_spike/metrics/report_store.dart';
import 'package:posego_pose_spike/metrics/session_report.dart';
import 'package:posego_pose_spike/metrics/stats.dart';

void main() {
  group('stats', () {
    test('percentile 線性內插', () {
      final values = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0];
      expect(percentile(values, 50), closeTo(5.5, 1e-9));
      expect(percentile(values, 95), closeTo(9.55, 1e-9));
      expect(percentile(values, 0), 1);
      expect(percentile(values, 100), 10);
      expect(percentile([42], 95), 42);
      expect(percentile([], 50), isNull);
      expect(() => percentile(values, 101), throwsRangeError);
    });

    test('percentile 不改動輸入順序', () {
      final values = [3.0, 1.0, 2.0];
      percentile(values, 50);
      expect(values, [3.0, 1.0, 2.0]);
    });

    test('perSecondCounts 每秒一格，範圍外忽略', () {
      const s = Duration.microsecondsPerSecond;
      final counts = perSecondCounts(
        [s - 1, s, s + 10, 2 * s + 5, 3 * s, -1],
        startMicros: 0,
        seconds: 3,
      );
      expect(counts, [1, 2, 1]);
    });

    test('fpsHistogram 每 5 FPS 一格，30 以上合併', () {
      final h = fpsHistogram([0, 4, 5, 14, 15, 29, 30, 60]);
      expect(h, {
        '0-4': 2,
        '5-9': 1,
        '10-14': 1,
        '15-19': 1,
        '20-24': 0,
        '25-29': 1,
        '30+': 2,
      });
    });

    test('summarize 空清單時數值為 null', () {
      expect(summarize([]), {
        'count': 0,
        'min': null,
        'mean': null,
        'p50': null,
        'p95': null,
        'max': null,
      });
    });
  });

  group('SessionRecorder', () {
    const s = Duration.microsecondsPerSecond;

    FrameSample sample(int micros, double latency, {bool detected = true}) =>
        FrameSample(
          resultMicros: micros,
          latencyMs: latency,
          conversionMs: 2,
          inferenceMs: latency - 5,
          detected: detected,
          meanConfidenceAll: detected ? 0.8 : null,
          meanConfidenceKey: detected ? 0.9 : null,
          jointAngleScore: detected ? 80 : null,
          landmarkDistanceScore: detected ? 60 : null,
        );

    test('只收記錄期間的結果，超過時間回傳 false', () {
      final recorder = SessionRecorder(startMicros: 10 * s, durationSeconds: 2);
      expect(recorder.add(sample(9 * s, 50)), isTrue); // 開始前，不計
      expect(recorder.add(sample(10 * s, 50)), isTrue);
      expect(recorder.add(sample(12 * s - 1, 50)), isTrue);
      expect(recorder.add(sample(12 * s, 50)), isFalse);
      expect(recorder.samples, hasLength(2));
    });

    test('報告包含 FPS 分佈、延遲 p50／p95、信心值與隱私欄位', () {
      final recorder = SessionRecorder(startMicros: 0, durationSeconds: 2)
        ..cameraFrames = 70
        ..droppedFrames = 30;
      // 第 0 秒 20 筆、第 1 秒 20 筆（其中 4 筆沒偵測到人），延遲 40..79 ms。
      for (var i = 0; i < 40; i++) {
        recorder.add(
          sample(i * s ~/ 20, 40.0 + i, detected: i < 20 || i % 5 != 0),
        );
      }
      final report = recorder.buildReport(
        scenario: TestScenario.lowLight,
        recordedAtUtc: DateTime.utc(2026, 12, 25, 8),
        context: {
          'device': {'model': 'test'},
        },
      );
      expect(report['schemaVersion'], 1);
      expect(report['scenario'], {'id': 'low_light', 'label': '低光'});
      expect(report['device'], {'model': 'test'});
      final frames = report['frames'] as Map;
      expect(frames['processedFrames'], 40);
      expect(frames['detectedFrames'], 36);
      expect(frames['detectionRate'], 0.9);
      expect(frames['cameraFrames'], 70);
      final fps = report['fps'] as Map;
      expect(fps['perSecond'], [20, 20]);
      expect(fps['p50'], 20);
      final latency = report['latencyMs'] as Map;
      expect(latency['p50'], 59.5);
      expect(latency['p95'], closeTo(77.05, 0.01));
      final confidence = report['confidence'] as Map;
      expect((confidence['meanKeyBodyLandmarks'] as Map)['mean'], 0.9);
      expect((confidence['meanKeyBodyLandmarks'] as Map)['count'], 36);
      expect(report['privacy'], {
        'imagesStored': false,
        'imagesUploaded': false,
        'rawLandmarksStored': false,
      });
    });
  });

  test('reportFileName 用 UTC 時間與情境 id', () {
    expect(
      reportFileName(
        platform: 'iOS',
        scenarioId: 'distance_3m',
        recordedAtUtc: DateTime.utc(2026, 12, 25, 8, 5, 9),
      ),
      'posego_spike_iOS_distance_3m_20261225T080509Z.json',
    );
  });
}
