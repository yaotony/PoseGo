"""姿勢圖鑑：GET /poses、GET /poses/{poseId}。圖鑑是公開內容，兩者都標 `@public`。"""

import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.orm import Session
from starlette.exceptions import HTTPException

from app import pose_catalog as catalog
from app.auth import public
from app.db.models import Pose
from app.db.session import get_db_session
from app.errors import ErrorEnvelope

router = APIRouter(tags=["Poses"])

DbSession = Annotated[Session, Depends(get_db_session)]


class PoseListResponse(BaseModel):
    items: list[catalog.PoseSummary]
    total: int
    limit: int
    offset: int


@router.get("/poses")
@public
def list_poses(
    db: DbSession,
    people_count: Annotated[int | None, Query(ge=1, le=50)] = None,
    gender: catalog.Gender | None = None,
    scene: Annotated[str | None, Query(min_length=1, max_length=80)] = None,
    style: Annotated[str | None, Query(min_length=1, max_length=80)] = None,
    difficulty: catalog.Difficulty | None = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> PoseListResponse:
    """已發布的姿勢，可依人數、性別、場景、風格、難度篩選（條件之間為 AND），依 slug 排序分頁。"""
    filters = catalog.PoseFilters(
        people_count=people_count,
        gender=gender,
        scene=scene,
        style=style,
        difficulty=difficulty,
    )
    stmt = catalog.published_filter(filters)
    total = catalog.count(db, stmt)
    page = db.scalars(stmt.order_by(Pose.slug).limit(limit).offset(offset)).all()
    return PoseListResponse(
        items=catalog.to_summaries(db, page), total=total, limit=limit, offset=offset
    )


@router.get("/poses/{poseId}", responses={404: {"model": ErrorEnvelope}})
@public
def get_pose(
    pose_id: Annotated[uuid.UUID, Path(alias="poseId")], db: DbSession
) -> catalog.PoseDetail:
    pose = db.scalars(
        select(Pose).where(Pose.id == pose_id, Pose.status == "published")
    ).one_or_none()
    if pose is None:
        raise HTTPException(404, "找不到這個姿勢。")
    return catalog.to_detail(db, pose)
