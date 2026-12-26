"""姿勢推薦：POST /recommendations（需登入，沿用預設拒絕）。

規則式推薦（provider = `rule-based`）：先依人數、難度、腳架友善過濾，
再以「場景相關度 x2 + 風格符合數」排序，同分依 slug。每次推薦寫一筆 recommendations
（只屬於目前使用者），之後可接選擇回饋或換成 AI 推薦。
"""

from typing import Annotated, Any

from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy import func, literal, select
from sqlalchemy.orm import Session

from app import pose_catalog as catalog
from app.auth import CurrentUser
from app.db.models import Pose, PoseSceneMapping, PoseStyleMapping, Recommendation, Scene, Style
from app.db.session import get_db_session

router = APIRouter(tags=["Recommendations"])

PROVIDER = "rule-based"


class RecommendationRequest(BaseModel):
    people_count: int = Field(ge=1, le=50)
    scene: str | None = Field(default=None, min_length=1, max_length=80)
    style: str | None = Field(default=None, min_length=1, max_length=80)
    difficulty: catalog.Difficulty | None = None
    tripod_friendly: bool = True
    limit: int = Field(default=5, ge=1, le=20)


class RecommendationResponse(BaseModel):
    items: list[catalog.PoseSummary]
    explanation: str


def _explanation(body: RecommendationRequest) -> str:
    parts = [f"{body.people_count} 人"]
    if body.scene:
        parts.append(f"場景 {body.scene}")
    if body.style:
        parts.append(f"風格 {body.style}")
    if body.difficulty:
        parts.append(f"難度 {body.difficulty}")
    if body.tripod_friendly:
        parts.append("適合腳架拍攝")
    return "依「" + "、".join(parts) + "」挑選，場景與風格越符合排越前面。"


def _score(body: RecommendationRequest) -> Any:
    """排序分數：場景相關度 x2 + 符合的風格數；沒指定的項目貢獻 0。"""
    scene_score: Any = literal(0)
    if body.scene:
        scene_score = (
            select(func.coalesce(func.max(PoseSceneMapping.relevance), 0))
            .join(Scene, Scene.id == PoseSceneMapping.scene_id)
            .where(PoseSceneMapping.pose_id == Pose.id, Scene.slug == body.scene)
            .scalar_subquery()
        )
    style_score: Any = literal(0)
    if body.style:
        style_score = (
            select(func.count())
            .select_from(PoseStyleMapping)
            .join(Style, Style.id == PoseStyleMapping.style_id)
            .where(PoseStyleMapping.pose_id == Pose.id, Style.slug == body.style)
            .scalar_subquery()
        )
    return scene_score * 2 + style_score


@router.post("/recommendations")
def create_recommendations(
    body: RecommendationRequest,
    user: CurrentUser,
    db: Annotated[Session, Depends(get_db_session)],
) -> RecommendationResponse:
    filters = catalog.PoseFilters(
        people_count=body.people_count,
        difficulty=body.difficulty,
        tripod_friendly=True if body.tripod_friendly else None,
    )
    stmt = (
        catalog.published_filter(filters).order_by(_score(body).desc(), Pose.slug).limit(body.limit)
    )
    poses = db.scalars(stmt).all()
    items = catalog.to_summaries(db, poses)

    db.add(
        Recommendation(
            user_id=user.id,
            request_context=body.model_dump(mode="json"),
            recommended_pose_ids=[str(p.id) for p in poses],
            provider=PROVIDER,
        )
    )
    db.commit()
    return RecommendationResponse(items=items, explanation=_explanation(body))
