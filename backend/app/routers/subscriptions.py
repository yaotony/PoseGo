"""/subscriptions：商店收據驗證與目前會員狀態（#96）。

- 收據驗不過回 422 `receipt_invalid`，不回 401：401 只代表 token 問題（docs/API_CONVENTIONS.md），
  App 收到 401 會走 refresh／登出流程。
- 路由用同步 `def`：FastAPI 放進 threadpool，可以直接做阻塞的商店 HTTP 呼叫。
"""

import logging
from datetime import UTC, datetime
from typing import Annotated

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app import subscriptions
from app.auth import CurrentUser
from app.db.session import get_db_session
from app.errors import ApiError, ErrorEnvelope
from app.logging_config import APP_LOGGER
from app.rate_limit import sensitive
from app.receipts import (
    Platform,
    ReceiptInvalidError,
    ReceiptVerifier,
    StoreUnavailableError,
    get_receipt_verifiers,
)
from app.schemas.subscriptions import MembershipStatusOut, SubscriptionVerifyRequest
from app.settings import Settings, get_settings

router = APIRouter(tags=["Subscriptions"])
logger = logging.getLogger(f"{APP_LOGGER}.subscriptions")

DbSession = Annotated[Session, Depends(get_db_session)]
Verifiers = Annotated[dict[Platform, ReceiptVerifier], Depends(get_receipt_verifiers)]
AppSettings = Annotated[Settings, Depends(get_settings)]

RECEIPT_INVALID = "receipt_invalid"
UNKNOWN_PRODUCT = "unknown_product"
STORE_UNAVAILABLE = "store_unavailable"


@router.post(
    "/subscriptions/verify",
    operation_id="verifySubscription",
    response_model=MembershipStatusOut,
    responses={409: {"model": ErrorEnvelope}},
)
@sensitive
def verify_subscription(
    body: SubscriptionVerifyRequest,
    user: CurrentUser,
    db: DbSession,
    verifiers: Verifiers,
    settings: AppSettings,
) -> MembershipStatusOut:
    if settings.plan_for_product(body.product_id) is None:
        raise ApiError(422, UNKNOWN_PRODUCT, "不認得的訂閱方案。")
    try:
        verified = verifiers[body.platform].verify(body.receipt_or_token)
    except ReceiptInvalidError:
        raise ApiError(422, RECEIPT_INVALID, "收據驗證失敗。") from None
    except StoreUnavailableError:
        raise ApiError(503, STORE_UNAVAILABLE, "暫時無法向商店確認購買，請稍後再試。") from None
    # 以商店回傳的 product id 為準，不採信 App 送來的值。
    plan = settings.plan_for_product(verified.product_id)
    if plan is None:
        raise ApiError(422, RECEIPT_INVALID, "收據的訂閱方案不屬於本 App。")
    subscriptions.record_verified(db, user, body.platform, verified, plan)
    logger.info(
        "訂閱驗證完成",
        extra={
            "platform": body.platform,
            "product_id": verified.product_id,
            "original_transaction_id": verified.original_transaction_id,
        },
    )
    return subscriptions.current_status(db, user, datetime.now(UTC))


@router.get("/subscriptions/me", operation_id="getMyMembership", response_model=MembershipStatusOut)
def get_my_membership(user: CurrentUser, db: DbSession) -> MembershipStatusOut:
    return subscriptions.current_status(db, user, datetime.now(UTC))
