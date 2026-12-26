import '../blazepose_topology.dart';

/// 身體左右側（以被拍的人自己的左右為準，與 MediaPipe 的 left／right 一致）。
enum BodySide {
  left,
  right;

  BodySide get opposite => this == left ? right : left;
}

/// 比對用的關節種類。角度一律是 2D 夾角 0–180 度。
enum JointKind {
  /// ∠手肘–肩–髖：手臂抬起的程度，0 度為手臂貼著身體，180 度為手臂伸到頭頂。
  shoulder,

  /// ∠肩–手肘–手腕：180 度為手臂伸直。
  elbow,

  /// ∠肩–髖–膝：180 度為身體與大腿成一直線（站直），90 度約為坐姿。
  hip,

  /// ∠髖–膝–踝：180 度為膝蓋伸直。
  knee,
}

/// 參考姿勢裡的一個關節（種類＋左右）。
enum CoachJoint {
  leftShoulder(JointKind.shoulder, BodySide.left),
  rightShoulder(JointKind.shoulder, BodySide.right),
  leftElbow(JointKind.elbow, BodySide.left),
  rightElbow(JointKind.elbow, BodySide.right),
  leftHip(JointKind.hip, BodySide.left),
  rightHip(JointKind.hip, BodySide.right),
  leftKnee(JointKind.knee, BodySide.left),
  rightKnee(JointKind.knee, BodySide.right);

  const CoachJoint(this.kind, this.side);

  final JointKind kind;
  final BodySide side;

  /// 左右互換的同一個關節（鏡像比對用）。
  CoachJoint get mirrored => of(kind, side.opposite);

  static CoachJoint of(JointKind kind, BodySide side) =>
      values.firstWhere((j) => j.kind == kind && j.side == side);

  /// 計算 ∠abc 的三個 BlazePose 關鍵點編號（b 為頂點）。
  (int, int, int) get landmarks {
    final left = side == BodySide.left;
    final shoulder = left ? BlazePose.leftShoulder : BlazePose.rightShoulder;
    final elbow = left ? BlazePose.leftElbow : BlazePose.rightElbow;
    final wrist = left ? BlazePose.leftWrist : BlazePose.rightWrist;
    final hip = left ? BlazePose.leftHip : BlazePose.rightHip;
    final knee = left ? BlazePose.leftKnee : BlazePose.rightKnee;
    final ankle = left ? BlazePose.leftAnkle : BlazePose.rightAnkle;
    return switch (kind) {
      JointKind.shoulder => (elbow, shoulder, hip),
      JointKind.elbow => (shoulder, elbow, wrist),
      JointKind.hip => (shoulder, hip, knee),
      JointKind.knee => (hip, knee, ankle),
    };
  }
}

/// 補足角度看不到的相對位置：兩個關鍵點的距離，以軀幹長（肩中點到髖中點）為單位，
/// 因此不受站得遠近與身高影響；左右對稱，鏡像時不變。
enum BodySpan {
  /// 兩腳踝的距離：雙腳打開多寬。
  stance(BlazePose.leftAnkle, BlazePose.rightAnkle),

  /// 兩手腕的距離：雙手靠多近。
  hands(BlazePose.leftWrist, BlazePose.rightWrist);

  const BodySpan(this.a, this.b);

  final int a;
  final int b;
}

/// 一個關節角度目標：與 [target] 相差不超過 [tolerance] 度即算到位。
class AngleTarget {
  const AngleTarget({
    required this.joint,
    required this.target,
    required this.tolerance,
  });

  factory AngleTarget.fromJson(Map<String, Object?> json) {
    final name = json['joint'];
    final joint = CoachJoint.values.where((j) => j.name == name).firstOrNull;
    if (joint == null) {
      throw FormatException('未知的關節：$name');
    }
    return AngleTarget(
      joint: joint,
      target: _number(json, 'target', min: 0, max: 180),
      tolerance: _number(json, 'tolerance', min: 1, max: 90),
    );
  }

  final CoachJoint joint;

  /// 目標角度（度）。
  final double target;

  /// 容差（度）。
  final double tolerance;

  Map<String, Object?> toJson() => {
    'joint': joint.name,
    'target': _round(target, 1),
    'tolerance': _round(tolerance, 1),
  };
}

/// 一個相對位置目標：[span] 的距離（軀幹長的倍數）與 [target] 相差不超過 [tolerance]。
class SpanTarget {
  const SpanTarget({
    required this.span,
    required this.target,
    required this.tolerance,
  });

  factory SpanTarget.fromJson(Map<String, Object?> json) {
    final name = json['span'];
    final span = BodySpan.values.where((s) => s.name == name).firstOrNull;
    if (span == null) {
      throw FormatException('未知的相對位置：$name');
    }
    return SpanTarget(
      span: span,
      target: _number(json, 'target', min: 0, max: 5),
      tolerance: _number(json, 'tolerance', min: 0.05, max: 3),
    );
  }

  final BodySpan span;
  final double target;
  final double tolerance;

  Map<String, Object?> toJson() => {
    'span': span.name,
    'target': _round(target, 2),
    'tolerance': _round(tolerance, 2),
  };
}

/// 一個姿勢的參考資料：關節角度目標、相對位置目標與人工審核紀錄。
///
/// 檔案放在 `mobile/assets/poses/references/<slug>.json`，格式見
/// `docs/COACH_REFERENCE_POSES.md`。只有 [reviewed] 為 true 的參考姿勢會產生修正提示；
/// 未審核的姿勢拍攝時只畫即時骨架（docs/PRODUCT_SPEC.md 的 Acceptance principles）。
class PoseReference {
  const PoseReference({
    required this.slug,
    required this.reviewed,
    this.reviewedBy,
    this.reviewedAt,
    this.source = '',
    this.notes = '',
    this.mirrorable = true,
    this.angles = const [],
    this.spans = const [],
    this.landmarks = const [],
  });

  /// 目前支援的檔案格式版本。
  static const schemaVersion = 1;

  factory PoseReference.fromJson(Map<String, Object?> json) {
    final version = json['schemaVersion'];
    if (version != schemaVersion) {
      throw FormatException('不支援的 schemaVersion：$version');
    }
    final slug = json['slug'];
    if (slug is! String || slug.isEmpty) {
      throw const FormatException('缺少 slug');
    }
    final reviewed = json['reviewed'];
    if (reviewed is! bool) {
      throw const FormatException('reviewed 必須是 true 或 false');
    }
    final reviewedBy = json['reviewedBy'] as String?;
    final reviewedAt = json['reviewedAt'] as String?;
    if (reviewed && (reviewedBy == null || reviewedBy.trim().isEmpty)) {
      throw const FormatException('reviewed 為 true 時必須填 reviewedBy');
    }
    if (reviewed &&
        (reviewedAt == null || DateTime.tryParse(reviewedAt) == null)) {
      throw const FormatException(
        'reviewed 為 true 時 reviewedAt 必須是 YYYY-MM-DD',
      );
    }
    final angles = [
      for (final a in (json['angles'] as List? ?? const []))
        AngleTarget.fromJson((a as Map).cast<String, Object?>()),
    ];
    final spans = [
      for (final s in (json['spans'] as List? ?? const []))
        SpanTarget.fromJson((s as Map).cast<String, Object?>()),
    ];
    if (reviewed && angles.isEmpty) {
      throw const FormatException('已審核的參考姿勢至少要有一個關節角度目標');
    }
    final joints = angles.map((a) => a.joint).toSet();
    if (joints.length != angles.length) {
      throw const FormatException('同一個關節不能出現兩次');
    }
    return PoseReference(
      slug: slug,
      reviewed: reviewed,
      reviewedBy: reviewedBy,
      reviewedAt: reviewedAt,
      source: json['source'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      mirrorable: json['mirrorable'] as bool? ?? true,
      angles: angles,
      spans: spans,
      landmarks: [
        for (final l in (json['landmarks'] as List? ?? const []))
          ReferenceLandmark.fromJson((l as Map).cast<String, Object?>()),
      ],
    );
  }

  final String slug;

  /// 是否經人工審核。false 時不產生任何修正提示。
  final bool reviewed;

  /// 審核者。
  final String? reviewedBy;

  /// 審核日期（YYYY-MM-DD）。
  final String? reviewedAt;

  /// 參考值的來源，例如依示範照推估或實機錄製。
  final String source;

  final String notes;

  /// 是否接受左右相反的做法（例如舉右手代替左手）。
  final bool mirrorable;

  final List<AngleTarget> angles;
  final List<SpanTarget> spans;

  /// 錄製工具留下的原始關鍵點（審核參考用，比對時不使用）。
  final List<ReferenceLandmark> landmarks;

  /// 會不會產生修正提示。
  bool get coachable => reviewed && angles.isNotEmpty;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'slug': slug,
    'reviewed': reviewed,
    'reviewedBy': reviewedBy,
    'reviewedAt': reviewedAt,
    'source': source,
    'notes': notes,
    'mirrorable': mirrorable,
    'angles': [for (final a in angles) a.toJson()],
    'spans': [for (final s in spans) s.toJson()],
    if (landmarks.isNotEmpty)
      'landmarks': [for (final l in landmarks) l.toJson()],
  };
}

/// 錄製時的關鍵點（座標已乘上畫面寬高比，單位與比對時相同）。
class ReferenceLandmark {
  const ReferenceLandmark({
    required this.index,
    required this.x,
    required this.y,
    required this.confidence,
  });

  factory ReferenceLandmark.fromJson(Map<String, Object?> json) =>
      ReferenceLandmark(
        index: (json['index'] as num).toInt(),
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        confidence: (json['confidence'] as num).toDouble(),
      );

  final int index;
  final double x;
  final double y;
  final double confidence;

  Map<String, Object?> toJson() => {
    'index': index,
    'x': _round(x, 4),
    'y': _round(y, 4),
    'confidence': _round(confidence, 2),
  };
}

double _number(
  Map<String, Object?> json,
  String key, {
  required double min,
  required double max,
}) {
  final value = json[key];
  if (value is! num || value < min || value > max) {
    throw FormatException('$key 必須是 $min 到 $max 之間的數字，實際為 $value');
  }
  return value.toDouble();
}

num _round(double value, int digits) {
  final rounded = double.parse(value.toStringAsFixed(digits));
  return rounded == rounded.roundToDouble() ? rounded.toInt() : rounded;
}
