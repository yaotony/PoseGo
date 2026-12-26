"""/sessions：目前使用者上傳的拍攝 session metadata。

只收 metadata（見 app/schemas/sessions.py）；不收照片與關鍵點。
"""

import base64
import binascii
import uuid
from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Response
from sqlalchemy import select, tuple_
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.auth import CurrentUser, scope_to_user
from app.db.models import CaptureSession
from app.db.session import get_db_session
from app.schemas.sessions import SessionCreate, SessionListResponse, SessionOut

router = APIRouter(tags=["Capture"])

DbSession = Annotated[Session, Depends(get_db_session)]
_MSG_BAD_CURSOR = "cursor 無效。"


def _to_out(row: CaptureSession) -> SessionOut:
    return SessionOut(
        id=row.id,
        client_session_id=row.client_session_id,
        pose_slug=row.pose_slug,
        scene_slug=row.scene_slug,
        people_count=row.people_count,
        capture_mode=row.capture_mode,
        started_at=row.started_at,
        ended_at=row.ended_at,
        photo_count=row.photo_count,
        used_countdown=row.used_countdown,
    )


def _encode_cursor(row: CaptureSession) -> str:
    raw = f"{row.started_at.isoformat()}|{row.id}"
    return base64.urlsafe_b64encode(raw.encode()).decode()


def _decode_cursor(cursor: str) -> tuple[datetime, uuid.UUID]:
    try:
        started, _, row_id = base64.urlsafe_b64decode(cursor.encode()).decode().partition("|")
        return datetime.fromisoformat(started), uuid.UUID(row_id)
    except (binascii.Error, ValueError):
        raise StarletteHTTPException(422, _MSG_BAD_CURSOR) from None


@router.post(
    "/sessions",
    operation_id="createSession",
    status_code=201,
    response_model=SessionOut,
    responses={200: {"model": SessionOut, "description": "Session already uploaded (replay)"}},
)
def create_session(
    body: SessionCreate, user: CurrentUser, db: DbSession, response: Response
) -> SessionOut:
    inserted_id = db.execute(
        insert(CaptureSession)
        .values(
            user_id=user.id,
            client_session_id=body.client_session_id,
            pose_slug=body.pose_slug,
            scene_slug=body.scene_slug,
            people_count=body.people_count,
            capture_mode=body.capture_mode,
            started_at=body.started_at,
            ended_at=body.ended_at,
            photo_count=body.photo_count,
            used_countdown=body.used_countdown,
        )
        .on_conflict_do_nothing(
            index_elements=[CaptureSession.user_id, CaptureSession.client_session_id]
        )
        .returning(CaptureSession.id)
    ).scalar_one_or_none()
    db.commit()
    statement = scope_to_user(select(CaptureSession), CaptureSession, user)
    if inserted_id is None:
        # 補送：同一個 client_session_id 已上傳過，回傳既有那筆（只看自己的）。
        response.status_code = 200
        statement = statement.where(CaptureSession.client_session_id == body.client_session_id)
    else:
        statement = statement.where(CaptureSession.id == inserted_id)
    return _to_out(db.scalars(statement).one())


@router.get("/sessions", operation_id="listSessions", response_model=SessionListResponse)
def list_sessions(
    user: CurrentUser,
    db: DbSession,
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
    cursor: str | None = None,
) -> SessionListResponse:
    statement = scope_to_user(select(CaptureSession), CaptureSession, user)
    if cursor is not None:
        started_at, row_id = _decode_cursor(cursor)
        statement = statement.where(
            tuple_(CaptureSession.started_at, CaptureSession.id) < (started_at, row_id)
        )
    rows = list(
        db.scalars(
            statement.order_by(CaptureSession.started_at.desc(), CaptureSession.id.desc()).limit(
                limit + 1
            )
        )
    )
    page = rows[:limit]
    return SessionListResponse(
        items=[_to_out(r) for r in page],
        next_cursor=_encode_cursor(page[-1]) if len(rows) > limit else None,
    )
