"""/me：目前使用者的帳號。刪除流程見 app/account.py。

端點皆標 `@sensitive`：Redis 故障時速率限制 fail-closed（回 503）。
"""

from typing import Annotated

from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app.account import delete_account
from app.auth import CurrentUser
from app.db.session import get_db_session
from app.rate_limit import sensitive

router = APIRouter(tags=["Account"])

DbSession = Annotated[Session, Depends(get_db_session)]


@router.delete("/me", operation_id="deleteAccount", status_code=204)
@sensitive
def delete_me(user: CurrentUser, db: DbSession) -> Response:
    delete_account(db, user)
    return Response(status_code=204)
