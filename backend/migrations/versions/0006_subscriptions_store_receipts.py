"""重建 subscriptions：改存商店（App Store／Google Play）驗證後的訂閱狀態（#96）。

Revision ID: 0006
Revises: 0005
Create Date: 2026-12-26

0001 建的 subscriptions 表是給金流服務（provider／provider_subscription_id／plan_code）用的，
狀態值是 trialing／past_due／cancelled，對不上商店的狀態，plan_code 也只有 40 字元裝不下
product id；而且從來沒有程式寫入過。改欄位名稱的話，約束名稱也要跟著改才符合 ORM 的命名規則，
所以直接重建。

為了不默默丟掉資料：升級與降級前都先確認表是空的，有資料就中止，請人工處理。
刪帳號時 subscriptions 照舊隨 users 的外鍵 CASCADE 刪除（app/account.py）。
"""

import uuid
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0006"
down_revision: str | None = "0005"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def _uuid() -> postgresql.UUID[uuid.UUID]:
    return postgresql.UUID(as_uuid=True)


def _now(name: str) -> sa.Column[object]:
    return sa.Column(
        name, sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
    )


def _require_empty(step: str) -> None:
    count = op.get_bind().execute(sa.text("SELECT count(*) FROM subscriptions")).scalar_one()
    if count > 0:
        raise RuntimeError(f"subscriptions 已有資料，0006 不能{step}，請先人工處理")


def upgrade() -> None:
    _require_empty("重建")
    op.drop_table("subscriptions")
    op.create_table(
        "subscriptions",
        sa.Column("id", _uuid(), server_default=sa.text("gen_random_uuid()"), nullable=False),
        sa.Column("user_id", _uuid(), nullable=False),
        sa.Column("platform", sa.String(10), nullable=False),
        sa.Column("product_id", sa.String(150), nullable=False),
        sa.Column("plan", sa.String(10), nullable=False),
        sa.Column("original_transaction_id", sa.String(255), nullable=False),
        sa.Column("status", sa.String(10), nullable=False),
        sa.Column("environment", sa.String(10), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        _now("last_verified_at"),
        _now("created_at"),
        _now("updated_at"),
        sa.PrimaryKeyConstraint("id", name="subscriptions_pkey"),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name="subscriptions_user_id_fkey", ondelete="CASCADE"
        ),
        sa.UniqueConstraint(
            "platform",
            "original_transaction_id",
            name="subscriptions_platform_original_transaction_id_key",
        ),
        sa.CheckConstraint("platform IN ('apple', 'google')", name="subscriptions_platform_check"),
        sa.CheckConstraint("plan IN ('yearly', 'monthly')", name="subscriptions_plan_check"),
        sa.CheckConstraint(
            "status IN ('active', 'grace', 'expired', 'revoked')",
            name="subscriptions_status_check",
        ),
        sa.CheckConstraint(
            "environment IN ('production', 'sandbox')", name="subscriptions_environment_check"
        ),
    )
    op.create_index(
        "idx_subscriptions_user_expires",
        "subscriptions",
        ["user_id", sa.text("expires_at DESC")],
    )


def downgrade() -> None:
    _require_empty("還原")
    op.drop_index("idx_subscriptions_user_expires", table_name="subscriptions")
    op.drop_table("subscriptions")
    # 與 0001 原樣相同。
    op.create_table(
        "subscriptions",
        sa.Column("id", _uuid(), server_default=sa.text("gen_random_uuid()"), nullable=False),
        sa.Column("user_id", _uuid(), nullable=False),
        sa.Column("provider", sa.String(40), nullable=False),
        sa.Column("provider_subscription_id", sa.String(255), nullable=True),
        sa.Column("plan_code", sa.String(40), nullable=False),
        sa.Column("status", sa.String(20), nullable=False),
        sa.Column("current_period_start", sa.DateTime(timezone=True), nullable=True),
        sa.Column("current_period_end", sa.DateTime(timezone=True), nullable=True),
        _now("created_at"),
        sa.PrimaryKeyConstraint("id", name="subscriptions_pkey"),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name="subscriptions_user_id_fkey", ondelete="CASCADE"
        ),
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
