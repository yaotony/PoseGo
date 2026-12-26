/// 訂閱方案。
enum MembershipPlan {
  yearly,
  monthly;

  static MembershipPlan? bySlug(Object? slug) {
    for (final p in values) {
      if (p.name == slug) return p;
    }
    return null;
  }
}

/// 會員狀態的來源：沒有資料、本機快取、或剛從伺服器取得。
enum MembershipSource { none, cache, server }

/// 目前的會員狀態（後端 `MembershipStatus` 的 App 端表示）。
class MembershipStatus {
  const MembershipStatus({
    required this.active,
    this.plan,
    this.expiresAt,
    this.platform,
    this.source = MembershipSource.none,
  });

  /// 免費（沒有訂閱）。
  static const free = MembershipStatus(active: false);

  /// 是否有有效訂閱（含扣款失敗的寬限期）。
  final bool active;
  final MembershipPlan? plan;
  final DateTime? expiresAt;

  /// `apple` 或 `google`。
  final String? platform;
  final MembershipSource source;

  MembershipStatus withSource(MembershipSource value) => MembershipStatus(
    active: active,
    plan: plan,
    expiresAt: expiresAt,
    platform: platform,
    source: value,
  );

  /// 寫入本機快取與解析 API 回應共用的格式（欄位同 API；不含 [source]）。
  Map<String, Object?> toJson() => {
    'active': active,
    'plan': plan?.name,
    'expires_at': expiresAt?.toUtc().toIso8601String(),
    'platform': platform,
  };

  /// 解析 API 回應或快取。格式不對時丟 [FormatException]。
  factory MembershipStatus.fromJson(
    Map<String, Object?> json, {
    MembershipSource source = MembershipSource.server,
  }) {
    final active = json['active'];
    if (active is! bool) throw const FormatException('active 不是布林值');
    final expires = json['expires_at'];
    final platform = json['platform'];
    return MembershipStatus(
      active: active,
      plan: MembershipPlan.bySlug(json['plan']),
      expiresAt: expires is String ? DateTime.parse(expires).toUtc() : null,
      platform: platform is String ? platform : null,
      source: source,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MembershipStatus &&
      other.active == active &&
      other.plan == plan &&
      other.expiresAt == expiresAt &&
      other.platform == platform &&
      other.source == source;

  @override
  int get hashCode => Object.hash(active, plan, expiresAt, platform, source);

  @override
  String toString() =>
      'MembershipStatus(active: $active, plan: $plan, expiresAt: $expiresAt, '
      'platform: $platform, source: $source)';
}
