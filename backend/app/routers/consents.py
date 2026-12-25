"""/consents：目前使用者的同意與撤回。規則見 app/consents.py。

敏感端點：#35 的 `@sensitive`（Redis 故障時 fail-closed 的速率限制）合併後要補上。
"""

from typing import Annotated

from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app import consents
from app.auth import CurrentUser
from app.db.session import get_db_session
from app.schemas.consents import ConsentCreate, ConsentPurpose, ConsentStatus, ConsentStatusList

router = APIRouter(tags=["Consents"])

DbSession = Annotated[Session, Depends(get_db_session)]


@router.get("/consents", operation_id="listConsents", response_model=ConsentStatusList)
def list_consents(user: CurrentUser, db: DbSession) -> ConsentStatusList:
    return ConsentStatusList(items=consents.list_status(db, user))


@router.post(
    "/consents",
    operation_id="recordConsent",
    status_code=201,
    response_model=ConsentStatus,
    responses={200: {"model": ConsentStatus, "description": "Same policy version already granted"}},
)
def record_consent(
    body: ConsentCreate, user: CurrentUser, db: DbSession, response: Response
) -> ConsentStatus:
    status, created = consents.record_decision(db, user, body)
    if not created:
        response.status_code = 200
    return status


@router.post(
    "/consents/{purpose}/withdraw",
    operation_id="withdrawConsent",
    response_model=ConsentStatus,
)
def withdraw_consent(purpose: ConsentPurpose, user: CurrentUser, db: DbSession) -> ConsentStatus:
    return consents.withdraw(db, user, purpose)
