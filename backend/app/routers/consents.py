"""/consents：目前使用者的同意與撤回。規則見 app/consents.py。

端點皆標 `@sensitive`：Redis 故障時速率限制 fail-closed（回 503）。
"""

from typing import Annotated

from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app import consents
from app.auth import CurrentUser
from app.db.session import get_db_session
from app.rate_limit import sensitive
from app.schemas.consents import ConsentCreate, ConsentPurpose, ConsentStatus, ConsentStatusList

router = APIRouter(tags=["Consents"])

DbSession = Annotated[Session, Depends(get_db_session)]


@router.get("/consents", operation_id="listConsents", response_model=ConsentStatusList)
@sensitive
def list_consents(user: CurrentUser, db: DbSession) -> ConsentStatusList:
    return ConsentStatusList(items=consents.list_status(db, user))


@router.post(
    "/consents",
    operation_id="recordConsent",
    status_code=201,
    response_model=ConsentStatus,
    responses={200: {"model": ConsentStatus, "description": "Same policy version already granted"}},
)
@sensitive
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
@sensitive
def withdraw_consent(purpose: ConsentPurpose, user: CurrentUser, db: DbSession) -> ConsentStatus:
    return consents.withdraw(db, user, purpose)
