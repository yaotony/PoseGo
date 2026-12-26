"""拍攝 session 的請求與回應 schema。

只收 metadata：姿勢 slug、場景、時間、張數、是否用自動倒數。
`extra="forbid"`：多帶任何欄位（例如照片或關鍵點）一律 422，schema 也沒有這類欄位。
"""

import uuid
from datetime import UTC, datetime, timedelta
from typing import Annotated, Literal, Self

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, StringConstraints, model_validator

PoseSlug = Annotated[str, StringConstraints(pattern=r"^[a-z0-9][a-z0-9-]*$", max_length=120)]
SceneSlug = Annotated[str, StringConstraints(pattern=r"^[a-z0-9][a-z0-9-]*$", max_length=80)]

_MAX_CLOCK_SKEW = timedelta(days=1)


class SessionCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    client_session_id: uuid.UUID = Field(
        description="App 產生的 UUID；同一個 id 重送只會建立一筆（補送 queue 的冪等性）。"
    )
    pose_slug: PoseSlug
    scene_slug: SceneSlug
    people_count: int = Field(default=1, ge=1, le=50)
    capture_mode: Literal["tripod"] = "tripod"
    started_at: AwareDatetime
    ended_at: AwareDatetime | None = None
    photo_count: int = Field(ge=0, le=1000)
    used_countdown: bool

    @model_validator(mode="after")
    def _check_times(self) -> Self:
        limit = datetime.now(UTC) + _MAX_CLOCK_SKEW
        if self.started_at > limit or (self.ended_at is not None and self.ended_at > limit):
            raise ValueError("時間不可晚於現在")
        if self.ended_at is not None and self.ended_at < self.started_at:
            raise ValueError("ended_at 不可早於 started_at")
        return self


class SessionOut(BaseModel):
    id: uuid.UUID
    client_session_id: uuid.UUID | None
    pose_slug: str | None
    scene_slug: str | None
    people_count: int
    capture_mode: str
    started_at: datetime
    ended_at: datetime | None
    photo_count: int
    used_countdown: bool


class SessionListResponse(BaseModel):
    items: list[SessionOut]
    next_cursor: str | None
