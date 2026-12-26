"""同意紀錄修正（THREAT_MODEL §6）與保存期限清除用的索引（#40）。

Revision ID: 0004
Revises: 0003
Create Date: 2026-12-25

consent_records：
- user_id 改為可為 NULL、外鍵改 ON DELETE SET NULL：刪帳號不再連帶刪掉同意與撤回紀錄（G-1）。
- 新增 subject_ref（HMAC-SHA256(CONSENT_SUBJECT_KEY, auth_subject)）：帳號刪除後仍能回應
  「某人是否曾同意」的查詢，但紀錄本身看不出是誰。
- 新增 policy_locale、policy_text_sha256、source、app_version、request_id（G-5、G-6）。
- purpose、source 加 CHECK（G-2）；withdrawn_at 只能出現在 granted=true 的紀錄、且不早於
  recorded_at（G-7）；(user_id, purpose) 查詢索引與「一個用途最多一筆有效同意」部分唯一索引（G-4）。
- 只新增（G-3）：trigger 擋下 DELETE，以及 withdrawn_at（只能設定一次）、user_id（只能改成
  NULL）以外的 UPDATE。

既有資料：0004 之前寫入的紀錄標成 source = 'legacy'，條款語系與雜湊留空，新 CHECK 不套用在
legacy 紀錄上（原樣保留作為舉證）；以 users.auth_subject（沒有時用 users.id）回填 subject_ref，
需要 CONSENT_SUBJECT_KEY（APP_ENV=local 時用開發用固定值）。同一用途有多筆有效同意時，
較舊的以下一筆的 recorded_at 設定 withdrawn_at。

sessions：新增 started_at 索引，供 `python -m app.retention` 依保存期限掃描。
"""

import hashlib
import hmac
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0004"
down_revision: str | None = "0003"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

_PURPOSES = "('cloud_photo_critique', 'cloud_scene_analysis', 'product_improvement')"

_APPEND_ONLY_FUNCTION = """
CREATE FUNCTION consent_records_append_only() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'consent_records is append-only: DELETE is not allowed';
    END IF;
    IF NEW.id IS DISTINCT FROM OLD.id
        OR NEW.subject_ref IS DISTINCT FROM OLD.subject_ref
        OR NEW.purpose IS DISTINCT FROM OLD.purpose
        OR NEW.policy_version IS DISTINCT FROM OLD.policy_version
        OR NEW.policy_locale IS DISTINCT FROM OLD.policy_locale
        OR NEW.policy_text_sha256 IS DISTINCT FROM OLD.policy_text_sha256
        OR NEW.source IS DISTINCT FROM OLD.source
        OR NEW.app_version IS DISTINCT FROM OLD.app_version
        OR NEW.request_id IS DISTINCT FROM OLD.request_id
        OR NEW.granted IS DISTINCT FROM OLD.granted
        OR NEW.recorded_at IS DISTINCT FROM OLD.recorded_at THEN
        RAISE EXCEPTION 'consent_records is append-only: only withdrawn_at may be set';
    END IF;
    IF NEW.user_id IS DISTINCT FROM OLD.user_id AND NEW.user_id IS NOT NULL THEN
        RAISE EXCEPTION 'consent_records.user_id may only be cleared (account deletion)';
    END IF;
    IF OLD.withdrawn_at IS NOT NULL AND NEW.withdrawn_at IS DISTINCT FROM OLD.withdrawn_at THEN
        RAISE EXCEPTION 'consent_records.withdrawn_at may only be set once';
    END IF;
    RETURN NEW;
END;
$$
"""


def _backfill_legacy_rows() -> None:
    bind = op.get_bind()
    rows = bind.execute(
        sa.text(
            "SELECT c.id, COALESCE(u.auth_subject, c.user_id::text) "
            "FROM consent_records c JOIN users u ON u.id = c.user_id"
        )
    ).all()
    if not rows:
        return
    # 只有既有資料需要金鑰；空庫不讀設定。
    from app.settings import get_settings

    key = get_settings().consent_subject_secret
    for row_id, subject in rows:
        ref = hmac.new(key, subject.encode(), hashlib.sha256).hexdigest()
        bind.execute(
            sa.text(
                "UPDATE consent_records SET subject_ref = :ref, source = 'legacy' WHERE id = :id"
            ),
            {"ref": ref, "id": row_id},
        )
    # 同一用途有多筆有效同意：較舊的以下一筆的時間撤回，只留最新一筆有效。
    bind.execute(
        sa.text(
            """
            UPDATE consent_records AS c
            SET withdrawn_at = GREATEST(c.recorded_at, n.next_recorded_at)
            FROM (
                SELECT id, LEAD(recorded_at) OVER (
                    PARTITION BY user_id, purpose ORDER BY recorded_at, id
                ) AS next_recorded_at
                FROM consent_records
                WHERE granted AND withdrawn_at IS NULL
            ) AS n
            WHERE c.id = n.id AND n.next_recorded_at IS NOT NULL
            """
        )
    )


def upgrade() -> None:
    op.add_column("consent_records", sa.Column("subject_ref", sa.String(64), nullable=True))
    op.add_column("consent_records", sa.Column("policy_locale", sa.String(12), nullable=True))
    op.add_column("consent_records", sa.Column("policy_text_sha256", sa.String(64), nullable=True))
    op.add_column("consent_records", sa.Column("source", sa.String(20), nullable=True))
    op.add_column("consent_records", sa.Column("app_version", sa.String(40), nullable=True))
    op.add_column("consent_records", sa.Column("request_id", sa.String(128), nullable=True))
    _backfill_legacy_rows()
    op.alter_column("consent_records", "subject_ref", nullable=False)
    op.alter_column("consent_records", "source", nullable=False)

    op.drop_constraint("consent_records_user_id_fkey", "consent_records", type_="foreignkey")
    op.alter_column("consent_records", "user_id", nullable=True)
    op.create_foreign_key(
        "consent_records_user_id_fkey",
        "consent_records",
        "users",
        ["user_id"],
        ["id"],
        ondelete="SET NULL",
    )

    op.create_check_constraint(
        "consent_records_purpose_check",
        "consent_records",
        f"source = 'legacy' OR purpose IN {_PURPOSES}",
    )
    op.create_check_constraint(
        "consent_records_source_check",
        "consent_records",
        "source IN ('ios', 'android', 'web', 'legacy')",
    )
    op.create_check_constraint(
        "consent_records_withdrawn_check",
        "consent_records",
        "source = 'legacy' OR withdrawn_at IS NULL OR granted",
    )
    op.create_check_constraint(
        "consent_records_withdrawn_after_check",
        "consent_records",
        "source = 'legacy' OR withdrawn_at IS NULL OR withdrawn_at >= recorded_at",
    )
    op.create_check_constraint(
        "consent_records_policy_evidence_check",
        "consent_records",
        "source = 'legacy' OR (policy_locale IS NOT NULL AND policy_text_sha256 IS NOT NULL)",
    )
    op.create_check_constraint(
        "consent_records_policy_text_sha256_check",
        "consent_records",
        "policy_text_sha256 IS NULL OR policy_text_sha256 ~ '^[0-9a-f]{64}$'",
    )

    op.create_index(
        "idx_consent_records_user_purpose_recorded",
        "consent_records",
        ["user_id", "purpose", sa.text("recorded_at DESC")],
    )
    op.create_index("idx_consent_records_subject_ref", "consent_records", ["subject_ref"])
    op.create_index(
        "uq_consent_records_active_grant",
        "consent_records",
        ["user_id", "purpose"],
        unique=True,
        postgresql_where=sa.text("granted AND withdrawn_at IS NULL"),
    )

    op.execute(_APPEND_ONLY_FUNCTION)
    op.execute(
        "CREATE TRIGGER consent_records_append_only BEFORE UPDATE OR DELETE ON consent_records "
        "FOR EACH ROW EXECUTE FUNCTION consent_records_append_only()"
    )

    op.create_index("idx_sessions_started", "sessions", ["started_at"])


def downgrade() -> None:
    op.drop_index("idx_sessions_started", table_name="sessions")

    op.execute("DROP TRIGGER consent_records_append_only ON consent_records")
    op.execute("DROP FUNCTION consent_records_append_only()")
    # 舊 schema 的 user_id 是 NOT NULL：帳號已刪除（user_id 為 NULL）的紀錄無法還原。
    op.execute("DELETE FROM consent_records WHERE user_id IS NULL")

    op.drop_index("uq_consent_records_active_grant", table_name="consent_records")
    op.drop_index("idx_consent_records_subject_ref", table_name="consent_records")
    op.drop_index("idx_consent_records_user_purpose_recorded", table_name="consent_records")
    for name in (
        "consent_records_policy_text_sha256_check",
        "consent_records_policy_evidence_check",
        "consent_records_withdrawn_after_check",
        "consent_records_withdrawn_check",
        "consent_records_source_check",
        "consent_records_purpose_check",
    ):
        op.drop_constraint(name, "consent_records", type_="check")

    op.drop_constraint("consent_records_user_id_fkey", "consent_records", type_="foreignkey")
    op.alter_column("consent_records", "user_id", nullable=False)
    op.create_foreign_key(
        "consent_records_user_id_fkey",
        "consent_records",
        "users",
        ["user_id"],
        ["id"],
        ondelete="CASCADE",
    )
    for column in (
        "request_id",
        "app_version",
        "source",
        "policy_text_sha256",
        "policy_locale",
        "subject_ref",
    ):
        op.drop_column("consent_records", column)
