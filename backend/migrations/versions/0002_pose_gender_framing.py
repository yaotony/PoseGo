"""姿勢圖鑑：poses 加上 gender、framing，場景 slug city-street 改為 city。

Revision ID: 0002
Revises: 0001
Create Date: 2026-12-25

- poses.gender：示範者性別（female／male／any），預設 any，所以既有資料不需補值就能升級。
- poses.framing：構圖（full／half），可為 NULL。
- 資料：場景 slug 與 assets/poses/catalog.json、App 對齊（city-street -> city）；
  seed 的示範照佔位 URL 由 .png 改為 .jpg（實際素材為 jpg）。兩者都是冪等的 UPDATE，
  空庫沒有列可更新，既有資料庫則保持單一場景、單一素材，不會留下舊 slug 或重複素材。
  之後再執行 `python -m app.seed` 補齊 32 式。
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0002"
down_revision: str | None = "0001"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column("poses", sa.Column("gender", sa.String(10), server_default="any", nullable=False))
    op.add_column("poses", sa.Column("framing", sa.String(10), nullable=True))
    op.create_check_constraint("poses_gender_check", "poses", "gender IN ('female', 'male', 'any')")
    op.create_check_constraint(
        "poses_framing_check", "poses", "framing IS NULL OR framing IN ('full', 'half')"
    )
    # 篩選用：依狀態與性別、依場景或風格查姿勢。
    op.create_index("idx_poses_status_gender", "poses", ["status", "gender"])
    op.create_index("idx_pose_scene_mapping_scene", "pose_scene_mapping", ["scene_id"])
    op.create_index("idx_pose_style_mapping_style", "pose_style_mapping", ["style_id"])

    op.execute(
        "UPDATE scenes SET slug = 'city' "
        "WHERE slug = 'city-street' AND NOT EXISTS (SELECT 1 FROM scenes WHERE slug = 'city')"
    )
    op.execute(
        "UPDATE pose_assets SET storage_key = regexp_replace(storage_key, '\\.png$', '.jpg') "
        "WHERE storage_key LIKE 'placeholder://poses/%.png'"
    )


def downgrade() -> None:
    # 資料更新（slug、副檔名）不反向：舊程式只認 slug 的 upsert，重跑舊 seed 會自行補回。
    op.drop_index("idx_pose_style_mapping_style", table_name="pose_style_mapping")
    op.drop_index("idx_pose_scene_mapping_scene", table_name="pose_scene_mapping")
    op.drop_index("idx_poses_status_gender", table_name="poses")
    op.drop_constraint("poses_framing_check", "poses", type_="check")
    op.drop_constraint("poses_gender_check", "poses", type_="check")
    op.drop_column("poses", "framing")
    op.drop_column("poses", "gender")
