"""SQLAlchemy 2 ORM models。

必須與 Alembic migration 一致（tests/test_migrations.py 會用 alembic 的 compare_metadata 檢查）。
約束與索引名稱沿用 PostgreSQL 對原 database/001_initial_schema.sql 自動產生的名稱，
讓 migration 建出來的 schema 與原 SQL 完全相同。
"""

import uuid
from datetime import datetime
from decimal import Decimal
from typing import Any

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    MetaData,
    Numeric,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    text,
)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column

# 與 PostgreSQL 預設命名一致：<table>_pkey、<table>_<cols>_key、<table>_<col>_fkey。
# CHECK 約束一律在下方明確給完整名稱。
NAMING_CONVENTION = {
    "pk": "%(table_name)s_pkey",
    "uq": "%(table_name)s_%(column_0_N_name)s_key",
    "fk": "%(table_name)s_%(column_0_name)s_fkey",
}

_UUID_PK_DEFAULT = text("gen_random_uuid()")
_NOW = text("now()")
_TRUE = text("true")


class Base(DeclarativeBase):
    metadata = MetaData(naming_convention=NAMING_CONVENTION)


def _uuid_pk() -> Mapped[uuid.UUID]:
    return mapped_column(UUID(as_uuid=True), primary_key=True, server_default=_UUID_PK_DEFAULT)


def _now_column() -> Mapped[datetime]:
    """TIMESTAMPTZ NOT NULL DEFAULT now()。"""
    return mapped_column(DateTime(timezone=True), nullable=False, server_default=_NOW)


def _fk(target: str, ondelete: str, *, nullable: bool) -> Mapped[Any]:
    return mapped_column(
        UUID(as_uuid=True), ForeignKey(target, ondelete=ondelete), nullable=nullable
    )


# --- 使用者 ---


class User(Base):
    __tablename__ = "users"
    __table_args__ = (
        CheckConstraint("status IN ('active', 'suspended', 'deleted')", name="users_status_check"),
        # 使用者以 (OIDC issuer, sub) 識別：sub 只在同一個提供者內唯一（issue #64、0005）。
        UniqueConstraint("auth_issuer", "auth_subject"),
        CheckConstraint(
            "(auth_issuer IS NULL) = (auth_subject IS NULL)", name="users_auth_identity_check"
        ),
    )

    id: Mapped[uuid.UUID] = _uuid_pk()
    # 正規 issuer（設定中該提供者的第一個 issuer），例如 https://accounts.google.com。
    auth_issuer: Mapped[str | None] = mapped_column(String(255))
    auth_subject: Mapped[str | None] = mapped_column(String(255))
    email: Mapped[str | None] = mapped_column(String(320), unique=True)
    display_name: Mapped[str | None] = mapped_column(String(100))
    locale: Mapped[str] = mapped_column(String(12), nullable=False, server_default="zh-TW")
    status: Mapped[str] = mapped_column(String(20), nullable=False, server_default="active")
    created_at: Mapped[datetime] = _now_column()
    updated_at: Mapped[datetime] = _now_column()


class UserPreference(Base):
    __tablename__ = "user_preferences"

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    preferred_styles: Mapped[list[Any]] = mapped_column(
        JSONB, nullable=False, server_default=text("'[]'::jsonb")
    )
    preferred_people_counts: Mapped[list[Any]] = mapped_column(
        JSONB, nullable=False, server_default=text("'[1,2]'::jsonb")
    )
    coaching_voice_enabled: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=_TRUE
    )
    haptics_enabled: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=_TRUE)
    created_at: Mapped[datetime] = _now_column()
    updated_at: Mapped[datetime] = _now_column()


# --- 姿勢內容 ---


class PoseCategory(Base):
    __tablename__ = "pose_categories"

    id: Mapped[uuid.UUID] = _uuid_pk()
    slug: Mapped[str] = mapped_column(String(80), nullable=False, unique=True)
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    description: Mapped[str | None] = mapped_column(Text)
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, server_default=text("0"))
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=_TRUE)


class Scene(Base):
    __tablename__ = "scenes"

    id: Mapped[uuid.UUID] = _uuid_pk()
    slug: Mapped[str] = mapped_column(String(80), nullable=False, unique=True)
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    description: Mapped[str | None] = mapped_column(Text)
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=_TRUE)


class Style(Base):
    __tablename__ = "styles"

    id: Mapped[uuid.UUID] = _uuid_pk()
    slug: Mapped[str] = mapped_column(String(80), nullable=False, unique=True)
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    description: Mapped[str | None] = mapped_column(Text)
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=_TRUE)


class Pose(Base):
    __tablename__ = "poses"
    __table_args__ = (
        CheckConstraint("people_min >= 1", name="poses_people_min_check"),
        CheckConstraint("people_max >= people_min", name="poses_check"),
        CheckConstraint(
            "difficulty IN ('beginner', 'intermediate', 'advanced')",
            name="poses_difficulty_check",
        ),
        CheckConstraint("status IN ('draft', 'published', 'archived')", name="poses_status_check"),
        CheckConstraint("gender IN ('female', 'male', 'any')", name="poses_gender_check"),
        CheckConstraint(
            "framing IS NULL OR framing IN ('full', 'half')", name="poses_framing_check"
        ),
    )

    id: Mapped[uuid.UUID] = _uuid_pk()
    category_id: Mapped[uuid.UUID | None] = _fk("pose_categories.id", "SET NULL", nullable=True)
    slug: Mapped[str] = mapped_column(String(120), nullable=False, unique=True)
    name: Mapped[str] = mapped_column(String(160), nullable=False)
    description: Mapped[str] = mapped_column(Text, nullable=False)
    people_min: Mapped[int] = mapped_column(SmallInteger, nullable=False, server_default=text("1"))
    people_max: Mapped[int] = mapped_column(SmallInteger, nullable=False, server_default=text("1"))
    difficulty: Mapped[str] = mapped_column(String(20), nullable=False, server_default="beginner")
    # 示範者性別（0002）：female／male／any（多人或不分性別）。
    gender: Mapped[str] = mapped_column(String(10), nullable=False, server_default="any")
    # 構圖（0002）：full／half。
    framing: Mapped[str | None] = mapped_column(String(10))
    camera_angle: Mapped[str | None] = mapped_column(String(40))
    tripod_friendly: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=_TRUE)
    body_instructions: Mapped[dict[str, Any]] = mapped_column(
        JSONB, nullable=False, server_default=text("'{}'::jsonb")
    )
    safety_notes: Mapped[str | None] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(20), nullable=False, server_default="draft")
    content_version: Mapped[int] = mapped_column(Integer, nullable=False, server_default=text("1"))
    created_at: Mapped[datetime] = _now_column()
    updated_at: Mapped[datetime] = _now_column()


class PoseAsset(Base):
    __tablename__ = "pose_assets"
    __table_args__ = (
        CheckConstraint(
            "asset_type IN ('human_demo_image', 'human_demo_video', 'skeleton_diagram', "
            "'thumbnail')",
            name="pose_assets_asset_type_check",
        ),
    )

    id: Mapped[uuid.UUID] = _uuid_pk()
    pose_id: Mapped[uuid.UUID] = _fk("poses.id", "CASCADE", nullable=False)
    asset_type: Mapped[str] = mapped_column(String(30), nullable=False)
    storage_key: Mapped[str] = mapped_column(Text, nullable=False)
    alt_text: Mapped[str | None] = mapped_column(Text)
    license_source: Mapped[str] = mapped_column(Text, nullable=False)
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, server_default=text("0"))
    created_at: Mapped[datetime] = _now_column()


class PoseKeypoint(Base):
    __tablename__ = "pose_keypoints"
    __table_args__ = (UniqueConstraint("pose_id", "template_name", "version"),)

    id: Mapped[uuid.UUID] = _uuid_pk()
    pose_id: Mapped[uuid.UUID] = _fk("poses.id", "CASCADE", nullable=False)
    template_name: Mapped[str] = mapped_column(String(120), nullable=False)
    landmark_schema: Mapped[str] = mapped_column(String(40), nullable=False)
    coordinate_space: Mapped[str] = mapped_column(
        String(30), nullable=False, server_default="normalized_2d"
    )
    keypoints: Mapped[Any] = mapped_column(JSONB, nullable=False)
    confidence_threshold: Mapped[Decimal] = mapped_column(
        Numeric(4, 3), nullable=False, server_default=text("0.50")
    )
    version: Mapped[int] = mapped_column(Integer, nullable=False, server_default=text("1"))


class PoseSceneMapping(Base):
    __tablename__ = "pose_scene_mapping"
    __table_args__ = (
        CheckConstraint("relevance BETWEEN 1 AND 5", name="pose_scene_mapping_relevance_check"),
    )

    pose_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("poses.id", ondelete="CASCADE"), primary_key=True
    )
    scene_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("scenes.id", ondelete="CASCADE"), primary_key=True
    )
    relevance: Mapped[int] = mapped_column(SmallInteger, nullable=False, server_default=text("3"))


class PoseStyleMapping(Base):
    __tablename__ = "pose_style_mapping"

    pose_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("poses.id", ondelete="CASCADE"), primary_key=True
    )
    style_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("styles.id", ondelete="CASCADE"), primary_key=True
    )


# --- 拍攝過程 ---


class CaptureSession(Base):
    """一次拍攝流程（資料表 sessions）。類別名稱避開與 SQLAlchemy Session 混淆。"""

    __tablename__ = "sessions"
    __table_args__ = (
        CheckConstraint("people_count >= 1", name="sessions_people_count_check"),
        CheckConstraint(
            "capture_mode IN ('tripod', 'assisted')", name="sessions_capture_mode_check"
        ),
        CheckConstraint(
            "photo_count >= 0 AND photo_count <= 1000", name="sessions_photo_count_check"
        ),
        UniqueConstraint("user_id", "client_session_id"),
    )

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID | None] = _fk("users.id", "SET NULL", nullable=True)
    scene_id: Mapped[uuid.UUID | None] = _fk("scenes.id", "SET NULL", nullable=True)
    people_count: Mapped[int] = mapped_column(
        SmallInteger, nullable=False, server_default=text("1")
    )
    style_id: Mapped[uuid.UUID | None] = _fk("styles.id", "SET NULL", nullable=True)
    selected_pose_id: Mapped[uuid.UUID | None] = _fk("poses.id", "SET NULL", nullable=True)
    capture_mode: Mapped[str] = mapped_column(String(20), nullable=False, server_default="tripod")
    started_at: Mapped[datetime] = _now_column()
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # App 上傳的 session metadata（#39）。只有這些欄位，不放照片、關鍵點或任何影像衍生資料。
    # 姿勢與場景用 App 內容庫的 slug 記錄（App 的 32 式不一定在伺服器姿勢庫），所以不是外鍵。
    pose_slug: Mapped[str | None] = mapped_column(String(120))
    scene_slug: Mapped[str | None] = mapped_column(String(80))
    photo_count: Mapped[int] = mapped_column(SmallInteger, nullable=False, server_default=text("0"))
    used_countdown: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=text("false")
    )
    # App 產生的 UUID，讓重送（補送 queue）不會重複建立。
    client_session_id: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True))


class SessionParticipant(Base):
    __tablename__ = "session_participants"
    __table_args__ = (UniqueConstraint("session_id", "participant_order"),)

    id: Mapped[uuid.UUID] = _uuid_pk()
    session_id: Mapped[uuid.UUID] = _fk("sessions.id", "CASCADE", nullable=False)
    role_label: Mapped[str | None] = mapped_column(String(40))
    participant_order: Mapped[int] = mapped_column(
        SmallInteger, nullable=False, server_default=text("1")
    )


class PhotoRecord(Base):
    __tablename__ = "photo_records"

    id: Mapped[uuid.UUID] = _uuid_pk()
    session_id: Mapped[uuid.UUID] = _fk("sessions.id", "CASCADE", nullable=False)
    storage_key: Mapped[str | None] = mapped_column(Text)
    local_only: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=_TRUE)
    uploaded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    captured_at: Mapped[datetime] = _now_column()
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class PhotoEvaluation(Base):
    __tablename__ = "photo_evaluations"
    __table_args__ = (
        CheckConstraint(
            "evaluation_type IN ('pose_match', 'framing', 'technical_quality')",
            name="photo_evaluations_evaluation_type_check",
        ),
        CheckConstraint("score >= 0 AND score <= 100", name="photo_evaluations_score_check"),
    )

    id: Mapped[uuid.UUID] = _uuid_pk()
    photo_id: Mapped[uuid.UUID] = _fk("photo_records.id", "CASCADE", nullable=False)
    evaluation_type: Mapped[str] = mapped_column(String(30), nullable=False)
    score: Mapped[Decimal | None] = mapped_column(Numeric(5, 2))
    details: Mapped[dict[str, Any]] = mapped_column(
        JSONB, nullable=False, server_default=text("'{}'::jsonb")
    )
    model_provider: Mapped[str | None] = mapped_column(String(80))
    model_version: Mapped[str | None] = mapped_column(String(120))
    created_at: Mapped[datetime] = _now_column()


class Favorite(Base):
    __tablename__ = "favorites"

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    # 以姿勢 slug 識別（App 內容庫的 slug，不要求存在於伺服器姿勢庫）。
    pose_slug: Mapped[str] = mapped_column(String(120), primary_key=True)
    # 該 slug 對得上伺服器姿勢庫時才填。
    pose_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("poses.id", ondelete="CASCADE")
    )
    created_at: Mapped[datetime] = _now_column()


class Recommendation(Base):
    __tablename__ = "recommendations"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID | None] = _fk("users.id", "SET NULL", nullable=True)
    session_id: Mapped[uuid.UUID | None] = _fk("sessions.id", "SET NULL", nullable=True)
    request_context: Mapped[dict[str, Any]] = mapped_column(
        JSONB, nullable=False, server_default=text("'{}'::jsonb")
    )
    recommended_pose_ids: Mapped[list[Any]] = mapped_column(
        JSONB, nullable=False, server_default=text("'[]'::jsonb")
    )
    selected_pose_id: Mapped[uuid.UUID | None] = _fk("poses.id", "SET NULL", nullable=True)
    provider: Mapped[str | None] = mapped_column(String(80))
    created_at: Mapped[datetime] = _now_column()


# --- 訂閱、用量、同意 ---


SUBSCRIPTION_PLATFORMS = ("apple", "google")
SUBSCRIPTION_PLANS = ("yearly", "monthly")
SUBSCRIPTION_STATUSES = ("active", "grace", "expired", "revoked")
SUBSCRIPTION_ENVIRONMENTS = ("production", "sandbox")


class Subscription(Base):
    """商店驗證後的訂閱（migration 0005，#96）。

    只存驗證結果，不存收據原文與付款資料；同一筆商店交易（platform + original_transaction_id）
    只對應一個帳號。刪帳號時隨 users 的外鍵 CASCADE 刪除。
    """

    __tablename__ = "subscriptions"
    __table_args__ = (
        UniqueConstraint("platform", "original_transaction_id"),
        CheckConstraint("platform IN ('apple', 'google')", name="subscriptions_platform_check"),
        CheckConstraint("plan IN ('yearly', 'monthly')", name="subscriptions_plan_check"),
        CheckConstraint(
            "status IN ('active', 'grace', 'expired', 'revoked')",
            name="subscriptions_status_check",
        ),
        CheckConstraint(
            "environment IN ('production', 'sandbox')", name="subscriptions_environment_check"
        ),
    )

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _fk("users.id", "CASCADE", nullable=False)
    platform: Mapped[str] = mapped_column(String(10), nullable=False)
    product_id: Mapped[str] = mapped_column(String(150), nullable=False)
    plan: Mapped[str] = mapped_column(String(10), nullable=False)
    original_transaction_id: Mapped[str] = mapped_column(String(255), nullable=False)
    status: Mapped[str] = mapped_column(String(10), nullable=False)
    environment: Mapped[str] = mapped_column(String(10), nullable=False)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    last_verified_at: Mapped[datetime] = _now_column()
    created_at: Mapped[datetime] = _now_column()
    updated_at: Mapped[datetime] = _now_column()


class AiUsageLog(Base):
    __tablename__ = "ai_usage_logs"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID | None] = _fk("users.id", "SET NULL", nullable=True)
    feature: Mapped[str] = mapped_column(String(60), nullable=False)
    provider: Mapped[str | None] = mapped_column(String(80))
    model: Mapped[str | None] = mapped_column(String(120))
    input_units: Mapped[int] = mapped_column(Integer, nullable=False, server_default=text("0"))
    output_units: Mapped[int] = mapped_column(Integer, nullable=False, server_default=text("0"))
    estimated_cost_usd: Mapped[Decimal | None] = mapped_column(Numeric(12, 6))
    latency_ms: Mapped[int | None] = mapped_column(Integer)
    status: Mapped[str] = mapped_column(String(20), nullable=False, server_default="success")
    created_at: Mapped[datetime] = _now_column()


CONSENT_PURPOSES = ("cloud_photo_critique", "cloud_scene_analysis", "product_improvement")
CONSENT_SOURCES = ("ios", "android", "web", "legacy")


def _in_list(column: str, values: tuple[str, ...]) -> str:
    return f"{column} IN ({', '.join(repr(v) for v in values)})"


class ConsentRecord(Base):
    """一筆同意紀錄代表一次決定；同意期間是 [recorded_at, withdrawn_at)（THREAT_MODEL §6.2）。

    只新增：資料庫 trigger（migration 0004）擋下 DELETE，以及 withdrawn_at、
    user_id（帳號刪除時 SET NULL）以外的 UPDATE；withdrawn_at 只能設定一次。
    `source = 'legacy'` 只用於 0004 之前寫入、缺少條款語系與雜湊的舊紀錄。
    """

    __tablename__ = "consent_records"
    __table_args__ = (
        # 0004 之前的舊紀錄（source = 'legacy'）原樣保留作為舉證，不套用新規則。
        CheckConstraint(
            f"source = 'legacy' OR {_in_list('purpose', CONSENT_PURPOSES)}",
            name="consent_records_purpose_check",
        ),
        CheckConstraint(_in_list("source", CONSENT_SOURCES), name="consent_records_source_check"),
        CheckConstraint(
            "source = 'legacy' OR withdrawn_at IS NULL OR granted",
            name="consent_records_withdrawn_check",
        ),
        CheckConstraint(
            "source = 'legacy' OR withdrawn_at IS NULL OR withdrawn_at >= recorded_at",
            name="consent_records_withdrawn_after_check",
        ),
        CheckConstraint(
            "source = 'legacy' OR (policy_locale IS NOT NULL AND policy_text_sha256 IS NOT NULL)",
            name="consent_records_policy_evidence_check",
        ),
        CheckConstraint(
            "policy_text_sha256 IS NULL OR policy_text_sha256 ~ '^[0-9a-f]{64}$'",
            name="consent_records_policy_text_sha256_check",
        ),
    )

    id: Mapped[uuid.UUID] = _uuid_pk()
    # 帳號刪除後設為 NULL；之後只能以 subject_ref 對應（THREAT_MODEL §6.2、§9 Q2）。
    user_id: Mapped[uuid.UUID | None] = _fk("users.id", "SET NULL", nullable=True)
    # HMAC-SHA256(CONSENT_SUBJECT_KEY, users.auth_subject) 的十六進位字串。
    subject_ref: Mapped[str] = mapped_column(String(64), nullable=False)
    # 0001 是 VARCHAR(80)；新用途代碼都在 40 字元內，為了不截斷舊紀錄維持 80。
    purpose: Mapped[str] = mapped_column(String(80), nullable=False)
    policy_version: Mapped[str] = mapped_column(String(40), nullable=False)
    policy_locale: Mapped[str | None] = mapped_column(String(12))
    policy_text_sha256: Mapped[str | None] = mapped_column(String(64))
    source: Mapped[str] = mapped_column(String(20), nullable=False)
    app_version: Mapped[str | None] = mapped_column(String(40))
    request_id: Mapped[str | None] = mapped_column(String(128))
    granted: Mapped[bool] = mapped_column(Boolean, nullable=False)
    recorded_at: Mapped[datetime] = _now_column()
    withdrawn_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


# --- 一般索引（名稱沿用原 SQL）---

Index("idx_poses_status_people", Pose.status, Pose.people_min, Pose.people_max)
Index("idx_poses_category", Pose.category_id)
Index("idx_poses_status_gender", Pose.status, Pose.gender)
Index("idx_pose_scene_mapping_scene", PoseSceneMapping.scene_id)
Index("idx_pose_style_mapping_style", PoseStyleMapping.style_id)
Index("idx_pose_assets_pose", PoseAsset.pose_id, PoseAsset.sort_order)
Index("idx_sessions_user_started", CaptureSession.user_id, CaptureSession.started_at.desc())
Index("idx_photo_records_session", PhotoRecord.session_id)
Index("idx_ai_usage_user_created", AiUsageLog.user_id, AiUsageLog.created_at.desc())
Index("idx_recommendations_created", Recommendation.created_at.desc())
Index(
    "idx_consent_records_user_purpose_recorded",
    ConsentRecord.user_id,
    ConsentRecord.purpose,
    ConsentRecord.recorded_at.desc(),
)
Index("idx_consent_records_subject_ref", ConsentRecord.subject_ref)
# 同一使用者、同一用途最多一筆有效同意。
Index(
    "uq_consent_records_active_grant",
    ConsentRecord.user_id,
    ConsentRecord.purpose,
    unique=True,
    postgresql_where=text("granted AND withdrawn_at IS NULL"),
)
# 會員狀態查詢：取使用者到期日最晚的訂閱（#96）。
Index("idx_subscriptions_user_expires", Subscription.user_id, Subscription.expires_at.desc())
# 保存期限清除（app/retention.py）以 started_at 掃描。
Index("idx_sessions_started", CaptureSession.started_at)
