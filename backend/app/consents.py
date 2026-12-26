"""同意紀錄的寫入與查詢規則（THREAT_MODEL §6.2、§6.3）。

- 一筆紀錄代表一次決定，同意期間是 [recorded_at, withdrawn_at)；時間一律用伺服器時間。
- 同意：已有同一政策版本的有效同意就不重複寫入；版本不同時先撤回舊的再新增。
- 明確拒絕（granted=false）：新增一筆；若有有效同意一併撤回。
- 撤回：對有效同意設定 withdrawn_at；沒有有效同意時不寫入（冪等）。
- 只新增：資料庫 trigger 擋下 DELETE 與 withdrawn_at、user_id 以外的 UPDATE（migration 0004）。
- 同一使用者的同意寫入以鎖住 users 列序列化，避免同時送出時違反「一個用途最多一筆有效同意」。
"""

import hashlib
import hmac
from typing import get_args

from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.db.models import ConsentRecord, User
from app.request_context import get_request_id
from app.schemas.consents import ConsentCreate, ConsentPurpose, ConsentStatus
from app.settings import get_settings

PURPOSES: tuple[ConsentPurpose, ...] = get_args(ConsentPurpose)


def subject_ref_for(subject: str, key: bytes) -> str:
    """帳號刪除後仍能對應同一個 OIDC sub 的假名化識別（HMAC-SHA256，十六進位）。

    公式刻意只含 sub、不含 issuer（issue #64 加入多 issuer 後仍維持）：
    - consent_records 有 trigger 禁止改寫 subject_ref，舊紀錄無法依新公式重算，
      改公式會讓同一個人的新舊紀錄對不起來。
    - 目前的提供者 sub 格式不會相撞：Google 是純數字，Apple 是 `000123.xxx.0123` 格式。
    見 docs/THREAT_MODEL.md 與 docs/adr/0001-oidc-multi-issuer.md。
    """
    return hmac.new(key, subject.encode(), hashlib.sha256).hexdigest()


def _subject_of(user: User) -> str:
    return user.auth_subject or str(user.id)


def _lock_user(db: Session, user: User) -> None:
    db.execute(select(User.id).where(User.id == user.id).with_for_update())


def _active_grant(db: Session, user: User, purpose: str) -> ConsentRecord | None:
    return db.scalars(
        select(ConsentRecord).where(
            ConsentRecord.user_id == user.id,
            ConsentRecord.purpose == purpose,
            ConsentRecord.granted.is_(True),
            ConsentRecord.withdrawn_at.is_(None),
        )
    ).one_or_none()


def _withdraw_active(db: Session, user: User, purpose: str | None = None) -> None:
    statement = update(ConsentRecord).where(
        ConsentRecord.user_id == user.id,
        ConsentRecord.granted.is_(True),
        ConsentRecord.withdrawn_at.is_(None),
    )
    if purpose is not None:
        statement = statement.where(ConsentRecord.purpose == purpose)
    db.execute(statement.values(withdrawn_at=func.now()))


def status_of(db: Session, user: User, purpose: ConsentPurpose) -> ConsentStatus:
    latest = db.scalars(
        select(ConsentRecord)
        .where(ConsentRecord.user_id == user.id, ConsentRecord.purpose == purpose)
        # 同一交易內寫入的紀錄時間相同：未撤回的（新的那筆）優先。
        .order_by(
            ConsentRecord.recorded_at.desc(),
            ConsentRecord.withdrawn_at.desc().nulls_first(),
            ConsentRecord.granted.asc(),
        )
        .limit(1)
    ).one_or_none()
    if latest is None:
        return ConsentStatus(
            purpose=purpose,
            granted=False,
            policy_version=None,
            recorded_at=None,
            withdrawn_at=None,
        )
    return ConsentStatus(
        purpose=purpose,
        granted=latest.granted and latest.withdrawn_at is None,
        policy_version=latest.policy_version,
        recorded_at=latest.recorded_at,
        withdrawn_at=latest.withdrawn_at,
    )


def list_status(db: Session, user: User) -> list[ConsentStatus]:
    return [status_of(db, user, purpose) for purpose in PURPOSES]


def record_decision(db: Session, user: User, body: ConsentCreate) -> tuple[ConsentStatus, bool]:
    """寫入一次同意或明確拒絕。回傳 (目前狀態, 是否新增了紀錄)。"""
    _lock_user(db, user)
    active = _active_grant(db, user, body.purpose)
    if body.granted and active is not None and active.policy_version == body.policy_version:
        db.rollback()
        return status_of(db, user, body.purpose), False
    if active is not None:
        _withdraw_active(db, user, body.purpose)
    db.add(
        ConsentRecord(
            user_id=user.id,
            subject_ref=subject_ref_for(_subject_of(user), get_settings().consent_subject_secret),
            purpose=body.purpose,
            policy_version=body.policy_version,
            policy_locale=body.policy_locale,
            policy_text_sha256=body.policy_text_sha256,
            source=body.source,
            app_version=body.app_version,
            request_id=get_request_id(),
            granted=body.granted,
        )
    )
    db.commit()
    return status_of(db, user, body.purpose), True


def withdraw(db: Session, user: User, purpose: ConsentPurpose) -> ConsentStatus:
    """撤回該用途的有效同意；沒有有效同意時不做任何事。"""
    _lock_user(db, user)
    _withdraw_active(db, user, purpose)
    db.commit()
    return status_of(db, user, purpose)


def withdraw_all(db: Session, user: User) -> None:
    """帳號刪除前撤回所有有效同意（不 commit，由呼叫端決定）。"""
    _withdraw_active(db, user)
