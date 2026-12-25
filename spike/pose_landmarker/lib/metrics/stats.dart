import 'dart:math' as math;

/// 線性內插百分位數（與 numpy 預設、Excel PERCENTILE.INC 相同），[p] 為 0–100。
/// 空清單回傳 null。
double? percentile(List<double> values, double p) {
  if (values.isEmpty) return null;
  if (p < 0 || p > 100) throw RangeError.range(p, 0, 100, 'p');
  final sorted = [...values]..sort();
  final rank = p / 100 * (sorted.length - 1);
  final lower = rank.floor();
  final upper = rank.ceil();
  if (lower == upper) return sorted[lower];
  return sorted[lower] + (sorted[upper] - sorted[lower]) * (rank - lower);
}

double? mean(Iterable<double> values) {
  var count = 0;
  var sum = 0.0;
  for (final v in values) {
    sum += v;
    count++;
  }
  return count == 0 ? null : sum / count;
}

/// 數值摘要，寫進 JSON 的格式。
Map<String, Object?> summarize(List<double> values, {int digits = 2}) {
  double? r(double? v) =>
      v == null ? null : double.parse(v.toStringAsFixed(digits));
  return {
    'count': values.length,
    'min': r(values.isEmpty ? null : values.reduce(math.min)),
    'mean': r(mean(values)),
    'p50': r(percentile(values, 50)),
    'p95': r(percentile(values, 95)),
    'max': r(values.isEmpty ? null : values.reduce(math.max)),
  };
}

/// 把事件時間（微秒）分到從 [startMicros] 開始、每秒一格的 [seconds] 個桶，
/// 回傳每秒的事件數（即該秒的 FPS）。範圍外的事件忽略。
List<int> perSecondCounts(
  Iterable<int> eventMicros, {
  required int startMicros,
  required int seconds,
}) {
  final counts = List<int>.filled(seconds, 0);
  for (final t in eventMicros) {
    final bucket = (t - startMicros) ~/ Duration.microsecondsPerSecond;
    if (t >= startMicros && bucket < seconds) counts[bucket]++;
  }
  return counts;
}

/// FPS 分佈：每 5 FPS 一格，30 以上合併。
const List<String> fpsHistogramBuckets = [
  '0-4',
  '5-9',
  '10-14',
  '15-19',
  '20-24',
  '25-29',
  '30+',
];

Map<String, int> fpsHistogram(List<int> perSecond) {
  final histogram = {for (final b in fpsHistogramBuckets) b: 0};
  for (final fps in perSecond) {
    final index = math.min(fps ~/ 5, fpsHistogramBuckets.length - 1);
    histogram.update(fpsHistogramBuckets[index], (n) => n + 1);
  }
  return histogram;
}
