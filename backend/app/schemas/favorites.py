"""收藏的請求與回應 schema。收藏以姿勢 slug 識別（App 內容庫的 slug）。"""

from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, ConfigDict, StringConstraints

PoseSlug = Annotated[str, StringConstraints(pattern=r"^[a-z0-9][a-z0-9-]*$", max_length=120)]


class FavoriteCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    pose_slug: PoseSlug


class FavoriteOut(BaseModel):
    pose_slug: str
    created_at: datetime


class FavoriteListResponse(BaseModel):
    items: list[FavoriteOut]
