"""users 以 (auth_issuer, auth_subject) 識別：支援多個 OIDC 提供者（issue #64）。

Revision ID: 0005
Revises: 0004
Create Date: 2026-12-26

- 新增 users.auth_issuer（VARCHAR(255)，可為 NULL）：寫入設定中該提供者的正規 issuer
  （例如 Google 的 https://accounts.google.com，Apple 的 https://appleid.apple.com）。
- 唯一鍵由 users_auth_subject_key（只有 sub）改成 users_auth_issuer_auth_subject_key：
  sub 只在同一個提供者內唯一，同一個 sub 在 Google 與 Apple 下是兩個不同的使用者。
- users_auth_identity_check：auth_issuer 與 auth_subject 必須同時有值或同時為 NULL。

既有資料：有 auth_subject 的列一律回填 'https://accounts.google.com'（owner 決定，正式環境
在這之前沒有任何使用者資料）。本機以 scripts/dev_auth.py 的開發金鑰建立的使用者因此對不上
dev issuer，下次用 dev token 呼叫時會建出新帳號；要沿用舊帳號可在本機手動執行
`UPDATE users SET auth_issuer = '<OIDC_ISSUER 的第一個值>' WHERE auth_issuer = 'https://accounts.google.com';`
（見 README）。回填值是固定字串，不讀環境變數，migration 結果不會隨環境不同。

downgrade：刪除 check 與新唯一鍵、重建 users_auth_subject_key、刪除 auth_issuer 欄位。
若同一個 sub 在不同 issuer 下各有一列，重建 users_auth_subject_key 會失敗，必須先人工合併
或刪除重複的使用者才能 downgrade。
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0005"
down_revision: str | None = "0004"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

_BACKFILL_ISSUER = "https://accounts.google.com"


def upgrade() -> None:
    op.add_column("users", sa.Column("auth_issuer", sa.String(255), nullable=True))
    op.execute(
        sa.text("UPDATE users SET auth_issuer = :issuer WHERE auth_subject IS NOT NULL").bindparams(
            issuer=_BACKFILL_ISSUER
        )
    )
    op.drop_constraint("users_auth_subject_key", "users", type_="unique")
    op.create_unique_constraint(
        "users_auth_issuer_auth_subject_key", "users", ["auth_issuer", "auth_subject"]
    )
    op.create_check_constraint(
        "users_auth_identity_check", "users", "(auth_issuer IS NULL) = (auth_subject IS NULL)"
    )


def downgrade() -> None:
    op.drop_constraint("users_auth_identity_check", "users", type_="check")
    op.drop_constraint("users_auth_issuer_auth_subject_key", "users", type_="unique")
    op.create_unique_constraint("users_auth_subject_key", "users", ["auth_subject"])
    op.drop_column("users", "auth_issuer")
