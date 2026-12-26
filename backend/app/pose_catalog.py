"""姿勢圖鑑的查詢與資料轉換（路由 /poses、/recommendations 共用）。

只讀 `status = 'published'` 的姿勢。一個姿勢可對應多個場景（pose_scene_mapping.relevance），
回應的 `scene` 是相關度最高的那一個（同分取 slug 較小者）。
"""

import uuid
from collections.abc import Sequence
from typing import Any, Literal

from pydantic import BaseModel
from sqlalchemy import Select, exists, func, select
from sqlalchemy.orm import Session

from app.db.models import (
    Pose,
    PoseAsset,
    PoseSceneMapping,
    PoseStyleMapping,
    Scene,
    Style,
)

Gender = Literal["female", "male", "any"]
Difficulty = Literal["beginner", "intermediate", "advanced"]
Framing = Literal["full", "half"]

# 縮圖優先順序：專用縮圖，其次示範照。
_THUMBNAIL_TYPES = ("thumbnail", "human_demo_image")


class PoseSummary(BaseModel):
    id: uuid.UUID
    slug: str
    name: str
    description: str
    people_min: int
    people_max: int
    difficulty: str
    gender: str
    framing: str | None
    scene: str | None
    styles: list[str]
    thumbnail_url: str | None


class PoseAssetOut(BaseModel):
    asset_type: str
    url: str


class PoseDetail(PoseSummary):
    body_instructions: dict[str, Any]
    camera_angle: str | None
    tripod_friendly: bool
    safety_notes: str | None
    assets: list[PoseAssetOut]


class PoseFilters(BaseModel):
    people_count: int | None = None
    gender: Gender | None = None
    scene: str | None = None
    style: str | None = None
    difficulty: Difficulty | None = None
    tripod_friendly: bool | None = None


def published_filter(filters: PoseFilters) -> Select[Pose]:
    """依條件組出已發布姿勢的查詢；不含排序與分頁。"""
    stmt = select(Pose).where(Pose.status == "published")
    if filters.people_count is not None:
        stmt = stmt.where(
            Pose.people_min <= filters.people_count, Pose.people_max >= filters.people_count
        )
    if filters.gender is not None:
        stmt = stmt.where(Pose.gender == filters.gender)
    if filters.difficulty is not None:
        stmt = stmt.where(Pose.difficulty == filters.difficulty)
    if filters.tripod_friendly is not None:
        stmt = stmt.where(Pose.tripod_friendly == filters.tripod_friendly)
    if filters.scene is not None:
        stmt = stmt.where(
            exists().where(
                PoseSceneMapping.pose_id == Pose.id,
                PoseSceneMapping.scene_id == Scene.id,
                Scene.slug == filters.scene,
                Scene.is_active.is_(True),
            )
        )
    if filters.style is not None:
        stmt = stmt.where(
            exists().where(
                PoseStyleMapping.pose_id == Pose.id,
                PoseStyleMapping.style_id == Style.id,
                Style.slug == filters.style,
                Style.is_active.is_(True),
            )
        )
    return stmt


def count(db: Session, stmt: Select[Pose]) -> int:
    return int(db.scalar(select(func.count()).select_from(stmt.order_by(None).subquery())) or 0)


def _scene_by_pose(db: Session, ids: Sequence[uuid.UUID]) -> dict[uuid.UUID, str]:
    rows = db.execute(
        select(PoseSceneMapping.pose_id, Scene.slug)
        .join(Scene, Scene.id == PoseSceneMapping.scene_id)
        .where(PoseSceneMapping.pose_id.in_(ids), Scene.is_active.is_(True))
        .order_by(PoseSceneMapping.relevance.asc(), Scene.slug.desc())
    ).all()
    # 相關度由低到高、slug 由大到小排序，後寫入的覆蓋前面的 = 相關度最高、同分取 slug 較小者。
    return {pose_id: slug for pose_id, slug in rows}


def _styles_by_pose(db: Session, ids: Sequence[uuid.UUID]) -> dict[uuid.UUID, list[str]]:
    rows = db.execute(
        select(PoseStyleMapping.pose_id, Style.slug)
        .join(Style, Style.id == PoseStyleMapping.style_id)
        .where(PoseStyleMapping.pose_id.in_(ids), Style.is_active.is_(True))
        .order_by(Style.slug)
    ).all()
    result: dict[uuid.UUID, list[str]] = {}
    for pose_id, slug in rows:
        result.setdefault(pose_id, []).append(slug)
    return result


def _assets_by_pose(db: Session, ids: Sequence[uuid.UUID]) -> dict[uuid.UUID, list[PoseAsset]]:
    rows = db.scalars(
        select(PoseAsset)
        .where(PoseAsset.pose_id.in_(ids))
        .order_by(PoseAsset.sort_order, PoseAsset.created_at, PoseAsset.id)
    ).all()
    result: dict[uuid.UUID, list[PoseAsset]] = {}
    for asset in rows:
        result.setdefault(asset.pose_id, []).append(asset)
    return result


def _thumbnail(assets: Sequence[PoseAsset]) -> str | None:
    for kind in _THUMBNAIL_TYPES:
        for asset in assets:
            if asset.asset_type == kind:
                return asset.storage_key
    return None


def to_summaries(db: Session, poses: Sequence[Pose]) -> list[PoseSummary]:
    """批次補上場景、風格與縮圖（每頁固定 3 個查詢，不隨筆數增加）。"""
    if not poses:
        return []
    ids = [p.id for p in poses]
    scenes = _scene_by_pose(db, ids)
    styles = _styles_by_pose(db, ids)
    assets = _assets_by_pose(db, ids)
    return [
        PoseSummary(
            id=p.id,
            slug=p.slug,
            name=p.name,
            description=p.description,
            people_min=p.people_min,
            people_max=p.people_max,
            difficulty=p.difficulty,
            gender=p.gender,
            framing=p.framing,
            scene=scenes.get(p.id),
            styles=styles.get(p.id, []),
            thumbnail_url=_thumbnail(assets.get(p.id, [])),
        )
        for p in poses
    ]


def to_detail(db: Session, pose: Pose) -> PoseDetail:
    summary = to_summaries(db, [pose])[0]
    assets = _assets_by_pose(db, [pose.id]).get(pose.id, [])
    return PoseDetail(
        **summary.model_dump(),
        body_instructions=pose.body_instructions,
        camera_angle=pose.camera_angle,
        tripod_friendly=pose.tripod_friendly,
        safety_notes=pose.safety_notes,
        assets=[PoseAssetOut(asset_type=a.asset_type, url=a.storage_key) for a in assets],
    )
