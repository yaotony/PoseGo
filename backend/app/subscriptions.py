"""會員訂閱的寫入與查詢（#96）。

- 同一筆商店交易（platform + original_transaction_id）只綁一個帳號；別的帳號送同一筆交易回 409
  （未決事項 3：之後可改成允許轉移，或用 StoreKit 的 appAccountToken 綁定）。
- 只存驗證結果，不存收據原文。
"""

from datetime import datetime
from typing import Literal, cast

from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.db.models import Subscription, User
from app.errors import ApiError
from app.receipts import Platform, VerifiedSubscription
from app.schemas.subscriptions import MembershipStatusOut

OWNED_BY_OTHER_ACCOUNT = "subscription_owned_by_other_account"
_MEMBER_STATUSES = ("active", "grace")

Plan = Literal["yearly", "monthly"]


def record_verified(
    db: Session, user: User, platform: Platform, verified: VerifiedSubscription, plan: Plan
) -> None:
    values = {
        "product_id": verified.product_id,
        "plan": plan,
        "status": verified.status,
        "environment": verified.environment,
        "expires_at": verified.expires_at,
    }
    statement = insert(Subscription).values(
        user_id=user.id,
        platform=platform,
        original_transaction_id=verified.original_transaction_id,
        **values,
    )
    row_id = db.execute(
        statement.on_conflict_do_update(
            index_elements=[Subscription.platform, Subscription.original_transaction_id],
            set_={**values, "last_verified_at": func.now(), "updated_at": func.now()},
            # 交易屬於別的帳號時不更新，RETURNING 也不會回傳任何列。
            where=Subscription.user_id == user.id,
        ).returning(Subscription.id)
    ).scalar_one_or_none()
    if row_id is None:
        db.rollback()
        raise ApiError(409, OWNED_BY_OTHER_ACCOUNT, "此訂閱已綁定其他帳號。")
    db.commit()


def _to_out(sub: Subscription, *, active: bool) -> MembershipStatusOut:
    return MembershipStatusOut(
        active=active,
        plan=cast(Plan, sub.plan),
        expires_at=sub.expires_at,
        platform=cast(Platform, sub.platform),
        status=cast(Literal["active", "grace", "expired", "revoked"], sub.status),
    )


def current_status(db: Session, user: User, now: datetime) -> MembershipStatusOut:
    owned = select(Subscription).where(Subscription.user_id == user.id)
    latest_first = (Subscription.expires_at.desc(), Subscription.updated_at.desc())
    member = db.scalars(
        owned.where(Subscription.status.in_(_MEMBER_STATUSES), Subscription.expires_at > now)
        .order_by(*latest_first)
        .limit(1)
    ).first()
    if member is not None:
        return _to_out(member, active=True)
    latest = db.scalars(owned.order_by(*latest_first).limit(1)).first()
    if latest is not None:
        return _to_out(latest, active=False)
    return MembershipStatusOut(active=False, plan=None, expires_at=None, platform=None, status=None)
