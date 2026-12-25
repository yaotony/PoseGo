"""/me：目前使用者的帳號。刪除流程見 app/account.py。

敏感端點：#35 的 `@sensitive`（Redis 故障時 fail-closed 的速率限制）合併後要補上。
"""

from typing import Annotated

from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app.account import delete_account
from app.auth import CurrentUser
from app.db.session import get_db_session

router = APIRouter(tags=["Account"])

DbSession = Annotated[Session, Depends(get_db_session)]


@router.delete("/me", operation_id="deleteAccount", status_code=204)
def delete_me(user: CurrentUser, db: DbSession) -> Response:
    delete_account(db, user)
    return Response(status_code=204)
