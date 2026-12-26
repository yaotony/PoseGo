"""收藏與拍攝 session 同步（#39）：favorites 改以姿勢 slug 識別，sessions 加 metadata 欄位。

Revision ID: 0003
Revises: 0002
Create Date: 2026-12-25

- favorites：新增 pose_slug 並改成主鍵 (user_id, pose_slug)；pose_id 改為可為 NULL。
  App 的姿勢內容庫以 slug 識別，且不一定存在於伺服器姿勢庫，所以不能要求 pose_id。
  既有資料以 poses.slug 回填 pose_slug。
- sessions：新增 pose_slug、scene_slug、photo_count、used_countdown、client_session_id，
  以及 (user_id, client_session_id) 唯一鍵（App 補送 queue 的冪等性）。
  這些都是 metadata；schema 不含照片、關鍵點或影像衍生資料的欄位。
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0003"
down_revision: str | None = "0002"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    # favorites
    op.add_column("favorites", sa.Column("pose_slug", sa.String(120), nullable=True))
    op.execute(
        "UPDATE favorites SET pose_slug = poses.slug FROM poses WHERE poses.id = favorites.pose_id"
    )
    op.alter_column("favorites", "pose_slug", nullable=False)
    op.drop_constraint("favorites_pkey", "favorites", type_="primary")
    op.create_primary_key("favorites_pkey", "favorites", ["user_id", "pose_slug"])
    op.alter_column("favorites", "pose_id", existing_type=postgresql.UUID(), nullable=True)

    # sessions
    op.add_column("sessions", sa.Column("pose_slug", sa.String(120), nullable=True))
    op.add_column("sessions", sa.Column("scene_slug", sa.String(80), nullable=True))
    op.add_column(
        "sessions",
        sa.Column("photo_count", sa.SmallInteger(), server_default=sa.text("0"), nullable=False),
    )
    op.add_column(
        "sessions",
        sa.Column("used_countdown", sa.Boolean(), server_default=sa.text("false"), nullable=False),
    )
    op.add_column(
        "sessions", sa.Column("client_session_id", postgresql.UUID(as_uuid=True), nullable=True)
    )
    op.create_check_constraint(
        "sessions_photo_count_check", "sessions", "photo_count >= 0 AND photo_count <= 1000"
    )
    op.create_unique_constraint(
        "sessions_user_id_client_session_id_key", "sessions", ["user_id", "client_session_id"]
    )


def downgrade() -> None:
    op.drop_constraint("sessions_user_id_client_session_id_key", "sessions", type_="unique")
    op.drop_constraint("sessions_photo_count_check", "sessions", type_="check")
    for column in (
        "client_session_id",
        "used_countdown",
        "photo_count",
        "scene_slug",
        "pose_slug",
    ):
        op.drop_column("sessions", column)

    # 只有對得上姿勢庫（pose_id 有值）的收藏能還原成舊 schema。
    op.execute("DELETE FROM favorites WHERE pose_id IS NULL")
    op.drop_constraint("favorites_pkey", "favorites", type_="primary")
    op.alter_column("favorites", "pose_id", existing_type=postgresql.UUID(), nullable=False)
    op.create_primary_key("favorites_pkey", "favorites", ["user_id", "pose_id"])
    op.drop_column("favorites", "pose_slug")
