import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Rect;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 把報告 JSON 存到 app 文件目錄的 spike_reports/，並用系統分享面板匯出。
///
/// 檔案只存在手機上；分享由使用者自己選擇目的地（AirDrop、存到檔案、通訊軟體等），
/// app 本身不做任何網路傳輸。iOS 也可以在「檔案」App →「我的 iPhone」→ PoseGo Spike 找到。
class ReportStore {
  const ReportStore();

  Future<Directory> directory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/spike_reports');
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> save(
    Map<String, Object?> report, {
    required String fileName,
  }) async {
    final dir = await directory();
    final file = File('${dir.path}/$fileName');
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString('${encoder.convert(report)}\n');
    return file;
  }

  Future<List<File>> list() async {
    final dir = await directory();
    final files =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  Future<void> share(List<File> files, {Rect? origin}) async {
    if (files.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final f in files) XFile(f.path, mimeType: 'application/json'),
        ],
        subject: 'PoseGo AI spike 量測結果',
        sharePositionOrigin: origin,
      ),
    );
  }
}

/// 檔名：`posego_spike_<platform>_<scenario>_<UTC 時間>.json`
String reportFileName({
  required String platform,
  required String scenarioId,
  required DateTime recordedAtUtc,
}) {
  String two(int n) => n.toString().padLeft(2, '0');
  final t = recordedAtUtc;
  final stamp =
      '${t.year}${two(t.month)}${two(t.day)}T${two(t.hour)}${two(t.minute)}${two(t.second)}Z';
  return 'posego_spike_${platform}_${scenarioId}_$stamp.json';
}
