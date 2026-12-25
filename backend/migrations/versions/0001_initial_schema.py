"""初始 schema：由 database/001_initial_schema.sql 手寫轉換。

Revision ID: 0001
Revises:
Create Date: 2026-12-25

逐表對照原 SQL 的欄位、型別、預設值、外鍵（含 ON DELETE）、索引、唯一鍵與 CHECK 約束；
約束名稱明確寫出，與 PostgreSQL 對原 SQL 自動命名的結果相同。
與原 SQL 的差異：
- 不執行 CREATE EXTENSION pgcrypto：gen_random_uuid() 自 PostgreSQL 13 起為內建函式（本專案為 17）。
- 不含 scenes／styles／pose_categories 的 INSERT：參考資料改由 `python -m app.seed` 以 slug upsert。
"""

import uuid
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0001"
down_revision: str | None = None
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# 依外鍵相依順序排列；downgrade 反向刪除。
TABLES = (
    "users",
    "user_preferences",
    "pose_categories",
    "scenes",
    "styles",
    "poses",
    "pose_assets",
    "pose_keypoints",
    "pose_scene_mapping",
    "pose_style_mapping",
    "sessions",
    "session_participants",
    "photo_records",
    "photo_evaluations",
    "favorites",
    "recommendations",
    "subscriptions",
    "ai_usage_logs",
    "consent_records",
)


def _uuid() -> postgresql.UUID[uuid.UUID]:
    return postgresql.UUID(as_uuid=True)


def _id() -> sa.Column[object]:
    return sa.Column("id", _uuid(), server_default=sa.text("gen_random_uuid()"), nullable=False)


def _now(name: str) -> sa.Column[object]:
    return sa.Column(
        name, sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
    )


def _true(name: str) -> sa.Column[object]:
    return sa.Column(name, sa.Boolean(), server_default=sa.text("true"), nullable=False)


def _fk(table: str, column: str, target: str, ondelete: str) -> sa.ForeignKeyConstraint:
    return sa.ForeignKeyConstraint(
        [column], [f"{target}.id"], name=f"{table}_{column}_fkey", ondelete=ondelete
    )


def upgrade() -> None:
    op.create_table(
        "users",
        _id(),
        sa.Column("auth_subject", sa.String(255), nullable=True),
        sa.Column("email", sa.String(320), nullable=True),
        sa.Column("display_name", sa.String(100), nullable=True),
        sa.Column("locale", sa.String(12), server_default="zh-TW", nullable=False),
        sa.Column("status", sa.String(20), server_default="active", nullable=False),
        _now("created_at"),
        _now("updated_at"),
        sa.PrimaryKeyConstraint("id", name="users_pkey"),
        sa.UniqueConstraint("auth_subject", name="users_auth_subject_key"),
        sa.UniqueConstraint("email", name="users_email_key"),
        sa.CheckConstraint(
            "status IN ('active', 'suspended', 'deleted')", name="users_status_check"
        ),
    )

    op.create_table(
        "user_preferences",
        sa.Column("user_id", _uuid(), nullable=False),
        sa.Column(
            "preferred_styles",
            postgresql.JSONB(),
            server_default=sa.text("'[]'::jsonb"),
            nullable=False,
        ),
        sa.Column(
            "preferred_people_counts",
            postgresql.JSONB(),
            server_default=sa.text("'[1,2]'::jsonb"),
            nullable=False,
        ),
        _true("coaching_voice_enabled"),
        _true("haptics_enabled"),
        _now("created_at"),
        _now("updated_at"),
        sa.PrimaryKeyConstraint("user_id", name="user_preferences_pkey"),
        _fk("user_preferences", "user_id", "users", "CASCADE"),
    )

    op.create_table(
        "pose_categories",
        _id(),
        sa.Column("slug", sa.String(80), nullable=False),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column("sort_order", sa.Integer(), server_default=sa.text("0"), nullable=False),
        _true("is_active"),
        sa.PrimaryKeyConstraint("id", name="pose_categories_pkey"),
        sa.UniqueConstraint("slug", name="pose_categories_slug_key"),
    )

    for table in ("scenes", "styles"):
        op.create_table(
            table,
            _id(),
            sa.Column("slug", sa.String(80), nullable=False),
            sa.Column("name", sa.String(120), nullable=False),
            sa.Column("description", sa.Text(), nullable=True),
            _true("is_active"),
            sa.PrimaryKeyConstraint("id", name=f"{table}_pkey"),
            sa.UniqueConstraint("slug", name=f"{table}_slug_key"),
        )

    op.create_table(
        "poses",
        _id(),
        sa.Column("category_id", _uuid(), nullable=True),
        sa.Column("slug", sa.String(120), nullable=False),
        sa.Column("name", sa.String(160), nullable=False),
        sa.Column("description", sa.Text(), nullable=False),
        sa.Column("people_min", sa.SmallInteger(), server_default=sa.text("1"), nullable=False),
        sa.Column("people_max", sa.SmallInteger(), server_default=sa.text("1"), nullable=False),
        sa.Column("difficulty", sa.String(20), server_default="beginner", nullable=False),
        sa.Column("camera_angle", sa.String(40), nullable=True),
        _true("tripod_friendly"),
        sa.Column(
            "body_instructions",
            postgresql.JSONB(),
            server_default=sa.text("'{}'::jsonb"),
            nullable=False,
        ),
        sa.Column("safety_notes", sa.Text(), nullable=True),
        sa.Column("status", sa.String(20), server_default="draft", nullable=False),
        sa.Column("content_version", sa.Integer(), server_default=sa.text("1"), nullable=False),
        _now("created_at"),
        _now("updated_at"),
        sa.PrimaryKeyConstraint("id", name="poses_pkey"),
        sa.UniqueConstraint("slug", name="poses_slug_key"),
        _fk("poses", "category_id", "pose_categories", "SET NULL"),
        sa.CheckConstraint("people_min >= 1", name="poses_people_min_check"),
        sa.CheckConstraint("people_max >= people_min", name="poses_check"),
        sa.CheckConstraint(
            "difficulty IN ('beginner', 'intermediate', 'advanced')",
            name="poses_difficulty_check",
        ),
        sa.CheckConstraint(
            "status IN ('draft', 'published', 'archived')", name="poses_status_check"
        ),
    )

    op.create_table(
        "pose_assets",
        _id(),
        sa.Column("pose_id", _uuid(), nullable=False),
        sa.Column("asset_type", sa.String(30), nullable=False),
        sa.Column("storage_key", sa.Text(), nullable=False),
        sa.Column("alt_text", sa.Text(), nullable=True),
        sa.Column("license_source", sa.Text(), nullable=False),
        sa.Column("sort_order", sa.Integer(), server_default=sa.text("0"), nullable=False),
        _now("created_at"),
        sa.PrimaryKeyConstraint("id", name="pose_assets_pkey"),
        _fk("pose_assets", "pose_id", "poses", "CASCADE"),
        sa.CheckConstraint(
            "asset_type IN ('human_demo_image', 'human_demo_video', 'skeleton_diagram', "
            "'thumbnail')",
            name="pose_assets_asset_type_check",
        ),
    )

    op.create_table(
        "pose_keypoints",
        _id(),
        sa.Column("pose_id", _uuid(), nullable=False),
        sa.Column("template_name", sa.String(120), nullable=False),
        sa.Column("landmark_schema", sa.String(40), nullable=False),
        sa.Column(
            "coordinate_space", sa.String(30), server_default="normalized_2d", nullable=False
        ),
        sa.Column("keypoints", postgresql.JSONB(), nullable=False),
        sa.Column(
            "confidence_threshold",
            sa.Numeric(4, 3),
            server_default=sa.text("0.50"),
            nullable=False,
        ),
        sa.Column("version", sa.Integer(), server_default=sa.text("1"), nullable=False),
        sa.PrimaryKeyConstraint("id", name="pose_keypoints_pkey"),
        _fk("pose_keypoints", "pose_id", "poses", "CASCADE"),
        sa.UniqueConstraint(
            "pose_id",
            "template_name",
            "version",
            name="pose_keypoints_pose_id_template_name_version_key",
        ),
    )

    op.create_table(
        "pose_scene_mapping",
        sa.Column("pose_id", _uuid(), nullable=False),
        sa.Column("scene_id", _uuid(), nullable=False),
        sa.Column("relevance", sa.SmallInteger(), server_default=sa.text("3"), nullable=False),
        sa.PrimaryKeyConstraint("pose_id", "scene_id", name="pose_scene_mapping_pkey"),
        _fk("pose_scene_mapping", "pose_id", "poses", "CASCADE"),
        _fk("pose_scene_mapping", "scene_id", "scenes", "CASCADE"),
        sa.CheckConstraint("relevance BETWEEN 1 AND 5", name="pose_scene_mapping_relevance_check"),
    )

    op.create_table(
        "pose_style_mapping",
        sa.Column("pose_id", _uuid(), nullable=False),
        sa.Column("style_id", _uuid(), nullable=False),
        sa.PrimaryKeyConstraint("pose_id", "style_id", name="pose_style_mapping_pkey"),
        _fk("pose_style_mapping", "pose_id", "poses", "CASCADE"),
        _fk("pose_style_mapping", "style_id", "styles", "CASCADE"),
    )

    op.create_table(
        "sessions",
        _id(),
        sa.Column("user_id", _uuid(), nullable=True),
        sa.Column("scene_id", _uuid(), nullable=True),
        sa.Column("people_count", sa.SmallInteger(), server_default=sa.text("1"), nullable=False),
        sa.Column("style_id", _uuid(), nullable=True),
        sa.Column("selected_pose_id", _uuid(), nullable=True),
        sa.Column("capture_mode", sa.String(20), server_default="tripod", nullable=False),
        _now("started_at"),
        sa.Column("ended_at", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("id", name="sessions_pkey"),
        _fk("sessions", "user_id", "users", "SET NULL"),
        _fk("sessions", "scene_id", "scenes", "SET NULL"),
        _fk("sessions", "style_id", "styles", "SET NULL"),
        _fk("sessions", "selected_pose_id", "poses", "SET NULL"),
        sa.CheckConstraint("people_count >= 1", name="sessions_people_count_check"),
        sa.CheckConstraint(
            "capture_mode IN ('tripod', 'assisted')", name="sessions_capture_mode_check"
        ),
    )

    op.create_table(
        "session_participants",
        _id(),
        sa.Column("session_id", _uuid(), nullable=False),
        sa.Column("role_label", sa.String(40), nullable=True),
        sa.Column(
            "participant_order", sa.SmallInteger(), server_default=sa.text("1"), nullable=False
        ),
        sa.PrimaryKeyConstraint("id", name="session_participants_pkey"),
        _fk("session_participants", "session_id", "sessions", "CASCADE"),
        sa.UniqueConstraint(
            "session_id",
            "participant_order",
            name="session_participants_session_id_participant_order_key",
        ),
    )

    op.create_table(
        "photo_records",
        _id(),
        sa.Column("session_id", _uuid(), nullable=False),
        sa.Column("storage_key", sa.Text(), nullable=True),
        _true("local_only"),
        sa.Column("uploaded_at", sa.DateTime(timezone=True), nullable=True),
        _now("captured_at"),
        sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("id", name="photo_records_pkey"),
        _fk("photo_records", "session_id", "sessions", "CASCADE"),
    )

    op.create_table(
        "photo_evaluations",
        _id(),
        sa.Column("photo_id", _uuid(), nullable=False),
        sa.Column("evaluation_type", sa.String(30), nullable=False),
        sa.Column("score", sa.Numeric(5, 2), nullable=True),
        sa.Column(
            "details", postgresql.JSONB(), server_default=sa.text("'{}'::jsonb"), nullable=False
        ),
        sa.Column("model_provider", sa.String(80), nullable=True),
        sa.Column("model_version", sa.String(120), nullable=True),
        _now("created_at"),
        sa.PrimaryKeyConstraint("id", name="photo_evaluations_pkey"),
        _fk("photo_evaluations", "photo_id", "photo_records", "CASCADE"),
        sa.CheckConstraint(
            "evaluation_type IN ('pose_match', 'framing', 'technical_quality')",
            name="photo_evaluations_evaluation_type_check",
        ),
        sa.CheckConstraint("score >= 0 AND score <= 100", name="photo_evaluations_score_check"),
    )

    op.create_table(
        "favorites",
        sa.Column("user_id", _uuid(), nullable=False),
        sa.Column("pose_id", _uuid(), nullable=False),
        _now("created_at"),
        sa.PrimaryKeyConstraint("user_id", "pose_id", name="favorites_pkey"),
        _fk("favorites", "user_id", "users", "CASCADE"),
        _fk("favorites", "pose_id", "poses", "CASCADE"),
    )

    op.create_table(
        "recommendations",
        _id(),
        sa.Column("user_id", _uuid(), nullable=True),
        sa.Column("session_id", _uuid(), nullable=True),
        sa.Column(
            "request_context",
            postgresql.JSONB(),
            server_default=sa.text("'{}'::jsonb"),
            nullable=False,
        ),
        sa.Column(
            "recommended_pose_ids",
            postgresql.JSONB(),
            server_default=sa.text("'[]'::jsonb"),
            nullable=False,
        ),
        sa.Column("selected_pose_id", _uuid(), nullable=True),
        sa.Column("provider", sa.String(80), nullable=True),
        _now("created_at"),
        sa.PrimaryKeyConstraint("id", name="recommendations_pkey"),
        _fk("recommendations", "user_id", "users", "SET NULL"),
        _fk("recommendations", "session_id", "sessions", "SET NULL"),
        _fk("recommendations", "selected_pose_id", "poses", "SET NULL"),
    )

    op.create_table(
        "subscriptions",
        _id(),
        sa.Column("user_id", _uuid(), nullable=False),
        sa.Column("provider", sa.String(40), nullable=False),
        sa.Column("provider_subscription_id", sa.String(255), nullable=True),
        sa.Column("plan_code", sa.String(40), nullable=False),
        sa.Column("status", sa.String(20), nullable=False),
        sa.Column("current_period_start", sa.DateTime(timezone=True), nullable=True),
        sa.Column("current_period_end", sa.DateTime(timezone=True), nullable=True),
        _now("created_at"),
        sa.PrimaryKeyConstraint("id", name="subscriptions_pkey"),
        _fk("subscriptions", "user_id", "users", "CASCADE"),
        sa.UniqueConstraint(
            "provider",
            "provider_subscription_id",
            name="subscriptions_provider_provider_subscription_id_key",
        ),
        sa.CheckConstraint(
            "status IN ('trialing', 'active', 'past_due', 'cancelled', 'expired')",
            name="subscriptions_status_check",
        ),
    )

    op.create_table(
        "ai_usage_logs",
        _id(),
        sa.Column("user_id", _uuid(), nullable=True),
        sa.Column("feature", sa.String(60), nullable=False),
        sa.Column("provider", sa.String(80), nullable=True),
        sa.Column("model", sa.String(120), nullable=True),
        sa.Column("input_units", sa.Integer(), server_default=sa.text("0"), nullable=False),
        sa.Column("output_units", sa.Integer(), server_default=sa.text("0"), nullable=False),
        sa.Column("estimated_cost_usd", sa.Numeric(12, 6), nullable=True),
        sa.Column("latency_ms", sa.Integer(), nullable=True),
        sa.Column("status", sa.String(20), server_default="success", nullable=False),
        _now("created_at"),
        sa.PrimaryKeyConstraint("id", name="ai_usage_logs_pkey"),
        _fk("ai_usage_logs", "user_id", "users", "SET NULL"),
    )

    op.create_table(
        "consent_records",
        _id(),
        sa.Column("user_id", _uuid(), nullable=False),
        sa.Column("purpose", sa.String(80), nullable=False),
        sa.Column("policy_version", sa.String(40), nullable=False),
        sa.Column("granted", sa.Boolean(), nullable=False),
        _now("recorded_at"),
        sa.Column("withdrawn_at", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("id", name="consent_records_pkey"),
        _fk("consent_records", "user_id", "users", "CASCADE"),
    )

    op.create_index("idx_poses_status_people", "poses", ["status", "people_min", "people_max"])
    op.create_index("idx_poses_category", "poses", ["category_id"])
    op.create_index("idx_pose_assets_pose", "pose_assets", ["pose_id", "sort_order"])
    op.create_index(
        "idx_sessions_user_started", "sessions", ["user_id", sa.literal_column("started_at DESC")]
    )
    op.create_index("idx_photo_records_session", "photo_records", ["session_id"])
    op.create_index(
        "idx_ai_usage_user_created",
        "ai_usage_logs",
        ["user_id", sa.literal_column("created_at DESC")],
    )
    op.create_index(
        "idx_recommendations_created",
        "recommendations",
        [sa.literal_column("created_at DESC")],
    )


def downgrade() -> None:
    # 一般索引隨資料表一併刪除；依外鍵相依反向刪表。
    for table in reversed(TABLES):
        op.drop_table(table)
