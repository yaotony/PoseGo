import 'dart:math';

/// 一次拍攝的 metadata，拍攝結束時上傳。
///
/// 只有這些欄位：姿勢 slug、場景、時間、張數、是否用自動倒數。
/// 刻意不含照片、關鍵點或任何影像衍生資料（見 docs/DATA_PRIVACY_SECURITY.md）。
class CaptureSessionRecord {
  const CaptureSessionRecord({
    required this.clientSessionId,
    required this.poseSlug,
    required this.sceneSlug,
    required this.startedAt,
    required this.endedAt,
    required this.photoCount,
    required this.usedCountdown,
    this.peopleCount = 1,
  });

  /// App 產生的 UUID；重送同一筆時伺服器靠它避免重複。
  final String clientSessionId;
  final String poseSlug;
  final String sceneSlug;
  final DateTime startedAt;
  final DateTime endedAt;
  final int photoCount;
  final bool usedCountdown;
  final int peopleCount;

  Map<String, Object?> toJson() => {
    'client_session_id': clientSessionId,
    'pose_slug': poseSlug,
    'scene_slug': sceneSlug,
    'people_count': peopleCount,
    'capture_mode': 'tripod',
    'started_at': startedAt.toUtc().toIso8601String(),
    'ended_at': endedAt.toUtc().toIso8601String(),
    'photo_count': photoCount,
    'used_countdown': usedCountdown,
  };

  factory CaptureSessionRecord.fromJson(Map<String, Object?> json) =>
      CaptureSessionRecord(
        clientSessionId: json['client_session_id']! as String,
        poseSlug: json['pose_slug']! as String,
        sceneSlug: json['scene_slug']! as String,
        peopleCount: json['people_count']! as int,
        startedAt: DateTime.parse(json['started_at']! as String),
        endedAt: DateTime.parse(json['ended_at']! as String),
        photoCount: json['photo_count']! as int,
        usedCountdown: json['used_countdown']! as bool,
      );

  /// 產生隨機（v4）UUID 字串。
  static String newClientSessionId([Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int from, int to) => bytes
        .sublist(from, to)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}
