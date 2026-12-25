"""/favorites：目前使用者的姿勢收藏。所有查詢都以目前使用者過濾（scope_to_user）。"""

from typing import Annotated

from fastapi import APIRouter, Depends, Response
from sqlalchemy import delete, func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.auth import CurrentUser, scope_to_user
from app.db.models import Favorite, Pose
from app.db.session import get_db_session
from app.errors import ErrorEnvelope
from app.schemas.favorites import FavoriteCreate, FavoriteListResponse, FavoriteOut, PoseSlug

router = APIRouter(tags=["Favorites"])

MAX_FAVORITES = 500
DbSession = Annotated[Session, Depends(get_db_session)]


@router.get("/favorites", operation_id="listFavorites", response_model=FavoriteListResponse)
def list_favorites(user: CurrentUser, db: DbSession) -> FavoriteListResponse:
    statement = scope_to_user(select(Favorite), Favorite, user)
    rows = db.scalars(statement.order_by(Favorite.created_at.desc(), Favorite.pose_slug)).all()
    return FavoriteListResponse(
        items=[FavoriteOut(pose_slug=r.pose_slug, created_at=r.created_at) for r in rows]
    )


@router.post(
    "/favorites",
    operation_id="addFavorite",
    status_code=201,
    response_model=FavoriteOut,
    responses={409: {"model": ErrorEnvelope}},
)
def add_favorite(body: FavoriteCreate, user: CurrentUser, db: DbSession) -> FavoriteOut:
    owned = scope_to_user(select(Favorite), Favorite, user).subquery()
    count = db.scalar(select(func.count()).select_from(owned))
    if (count or 0) >= MAX_FAVORITES:
        raise StarletteHTTPException(422, f"收藏數量已達上限（{MAX_FAVORITES}）。")
    pose_id = db.scalar(select(Pose.id).where(Pose.slug == body.pose_slug))
    created_at = db.execute(
        insert(Favorite)
        .values(user_id=user.id, pose_slug=body.pose_slug, pose_id=pose_id)
        .on_conflict_do_nothing(index_elements=[Favorite.user_id, Favorite.pose_slug])
        .returning(Favorite.created_at)
    ).scalar_one_or_none()
    if created_at is None:
        db.rollback()
        raise StarletteHTTPException(409, "已經收藏過這個姿勢。")
    db.commit()
    return FavoriteOut(pose_slug=body.pose_slug, created_at=created_at)


@router.delete(
    "/favorites/{pose_slug}",
    operation_id="removeFavorite",
    status_code=204,
    responses={404: {"model": ErrorEnvelope}},
)
def remove_favorite(pose_slug: PoseSlug, user: CurrentUser, db: DbSession) -> Response:
    # user_id 條件在 DELETE 本身：他人的收藏刪不到，與不存在同樣回 404。
    deleted = db.execute(
        delete(Favorite)
        .where(Favorite.user_id == user.id, Favorite.pose_slug == pose_slug)
        .returning(Favorite.pose_slug)
    ).scalar_one_or_none()
    if deleted is None:
        db.rollback()
        raise StarletteHTTPException(404, "找不到指定的資源。")
    db.commit()
    return Response(status_code=204)
