"""/consents 與 DELETE /me 的 API 測試：行為、授權、IDOR、刪帳號後資料查不到（需要 PostgreSQL）。"""

import hashlib
import hmac
import uuid
from collections.abc import Iterator
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Any

import pytest
from alembic import command
from alembic.config import Config
from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import Engine, create_engine, func, select, text
from sqlalchemy.exc import DBAPIError
from sqlalchemy.orm import Session, sessionmaker

from app.db.models import (
    CaptureSession,
    ConsentRecord,
    Favorite,
    PhotoRecord,
    Recommendation,
    User,
    UserPreference,
)
from app.db.session import get_db_session
from app.settings import LOCAL_DEV_CONSENT_SUBJECT_KEY
from tests.conftest import TokenFactory, bearer

BACKEND_DIR = Path(__file__).resolve().parents[1]
CON = "/api/v1/consents"
ME = "/api/v1/me"
FAV = "/api/v1/favorites"
SES = "/api/v1/sessions"
PURPOSE = "cloud_photo_critique"
SHA = hashlib.sha256("雲端照片分析\n說明".encode()).hexdigest()


@pytest.fixture
def db_engine(empty_database_url: str) -> Iterator[Engine]:
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.attributes["database_url"] = empty_database_url
    cfg.attributes["skip_logging_config"] = True
    command.upgrade(cfg, "head")
    engine = create_engine(empty_database_url)
    yield engine
    engine.dispose()


@pytest.fixture
def api(app: FastAPI, client: TestClient, db_engine: Engine) -> TestClient:
    factory = sessionmaker(bind=db_engine, expire_on_commit=False)

    def override() -> Iterator[Session]:
        with factory() as session:
            yield session

    app.dependency_overrides[get_db_session] = override
    return client


@pytest.fixture
def alice(make_token: TokenFactory) -> dict[str, str]:
    return bearer(make_token("oidc|alice"))


@pytest.fixture
def mallory(make_token: TokenFactory) -> dict[str, str]:
    return bearer(make_token("oidc|mallory"))


def grant_body(**overrides: Any) -> dict[str, Any]:
    body: dict[str, Any] = {
        "purpose": PURPOSE,
        "granted": True,
        "policy_version": "2026-12-25",
        "policy_locale": "zh-TW",
        "policy_text_sha256": SHA,
        "source": "android",
        "app_version": "0.1.0+1",
    }
    body.update(overrides)
    return body


def status_of(api: TestClient, headers: dict[str, str], purpose: str = PURPOSE) -> dict[str, Any]:
    items = api.get(CON, headers=headers).json()["items"]
    return next(i for i in items if i["purpose"] == purpose)


def user_id_of(engine: Engine, subject: str) -> uuid.UUID | None:
    with Session(engine) as db:
        return db.scalar(select(User.id).where(User.auth_subject == subject))


def records(engine: Engine, user_id: uuid.UUID | None = None) -> list[ConsentRecord]:
    with Session(engine) as db:
        statement = select(ConsentRecord).order_by(ConsentRecord.recorded_at, ConsentRecord.id)
        if user_id is not None:
            statement = statement.where(ConsentRecord.user_id == user_id)
        return list(db.scalars(statement))


# --- 授權 ---


@pytest.mark.parametrize(
    ("method", "path"),
    [
        ("GET", CON),
        ("POST", CON),
        ("POST", f"{CON}/{PURPOSE}/withdraw"),
        ("DELETE", ME),
    ],
)
def test_requires_authentication(api: TestClient, method: str, path: str) -> None:
    r = api.request(method, path)
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "unauthorized"


@pytest.mark.parametrize(
    ("method", "path", "body"),
    [
        ("GET", CON, None),
        ("POST", CON, grant_body()),
        ("POST", f"{CON}/{PURPOSE}/withdraw", None),
        ("DELETE", ME, None),
    ],
)
def test_inactive_account_is_403(
    api: TestClient,
    db_engine: Engine,
    alice: dict[str, str],
    method: str,
    path: str,
    body: dict[str, Any] | None,
) -> None:
    api.get(CON, headers=alice)  # 建立 users 列
    with Session(db_engine) as db:
        user = db.scalars(select(User).where(User.auth_subject == "oidc|alice")).one()
        user.status = "suspended"
        db.commit()
    r = api.request(method, path, json=body, headers=alice)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "account_inactive"
    # 停用的帳號不能刪除，也不能寫入同意。
    assert user_id_of(db_engine, "oidc|alice") is not None
    assert records(db_engine) == []


# --- 同意與撤回 ---


def test_initial_status_lists_every_purpose_as_not_granted(
    api: TestClient, alice: dict[str, str]
) -> None:
    items = api.get(CON, headers=alice).json()["items"]
    assert [i["purpose"] for i in items] == [
        "cloud_photo_critique",
        "cloud_scene_analysis",
        "product_improvement",
    ]
    assert all(
        i == {**i, "granted": False, "policy_version": None, "recorded_at": None} for i in items
    )


def test_grant_withdraw_and_grant_again(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    first = api.post(CON, json=grant_body(), headers=alice)
    assert first.status_code == 201
    assert first.json()["granted"] is True
    assert first.json()["policy_version"] == "2026-12-25"
    assert first.json()["withdrawn_at"] is None
    assert status_of(api, alice) == first.json()

    # 同一版本重送：不新增紀錄（App 補送是安全的）。
    again = api.post(CON, json=grant_body(), headers=alice)
    assert again.status_code == 200
    assert again.json() == first.json()
    assert len(records(db_engine)) == 1

    withdrawn = api.post(f"{CON}/{PURPOSE}/withdraw", headers=alice)
    assert withdrawn.status_code == 200
    assert withdrawn.json()["granted"] is False
    assert withdrawn.json()["withdrawn_at"] is not None
    assert status_of(api, alice)["granted"] is False

    # 再撤回一次：冪等，不改時間。
    assert api.post(f"{CON}/{PURPOSE}/withdraw", headers=alice).json() == withdrawn.json()

    # 撤回後再同意：新增一筆，不重用舊紀錄。
    regrant = api.post(CON, json=grant_body(), headers=alice)
    assert regrant.status_code == 201
    assert regrant.json()["granted"] is True
    rows = records(db_engine)
    assert [(r.granted, r.withdrawn_at is None) for r in rows] == [(True, False), (True, True)]


def test_new_policy_version_withdraws_previous_grant(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    api.post(CON, json=grant_body(policy_version="2026-12-25"), headers=alice)
    r = api.post(CON, json=grant_body(policy_version="2027-01-10"), headers=alice)
    assert r.status_code == 201
    assert r.json()["policy_version"] == "2027-01-10"
    assert r.json()["granted"] is True
    old, new = records(db_engine)
    assert old.withdrawn_at is not None
    assert new.withdrawn_at is None
    assert old.withdrawn_at == new.recorded_at


def test_explicit_decline_is_recorded_and_ends_active_grant(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    api.post(CON, json=grant_body(), headers=alice)
    r = api.post(CON, json=grant_body(granted=False), headers=alice)
    assert r.status_code == 201
    assert r.json()["granted"] is False
    assert r.json()["withdrawn_at"] is None  # 拒絕紀錄本身沒有撤回時間
    grant, decline = records(db_engine)
    assert grant.withdrawn_at is not None
    assert decline.granted is False


def test_record_stores_server_time_evidence_and_pseudonymous_subject(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    before = datetime.now(UTC)
    r = api.post(CON, json=grant_body(), headers={**alice, "X-Request-ID": "req-consent-1"})
    assert r.status_code == 201
    (row,) = records(db_engine)
    assert row.recorded_at >= before - timedelta(seconds=5)
    assert row.policy_locale == "zh-TW"
    assert row.policy_text_sha256 == SHA
    assert row.source == "android"
    assert row.app_version == "0.1.0+1"
    assert row.request_id == "req-consent-1"
    expected = hmac.new(
        LOCAL_DEV_CONSENT_SUBJECT_KEY.encode(), b"oidc|alice", hashlib.sha256
    ).hexdigest()
    assert row.subject_ref == expected
    assert "alice" not in row.subject_ref


@pytest.mark.parametrize(
    "overrides",
    [
        {"purpose": "on_device_live_coach"},  # 裝置端用途只存本機
        {"purpose": "marketing"},
        {"policy_text_sha256": "ABC"},
        {"policy_text_sha256": SHA.upper()},
        {"policy_locale": "zh_TW!"},
        {"policy_version": ""},
        {"source": "desktop"},
        {"source": "legacy"},  # 只給 migration 用
        {"recorded_at": "2020-01-01T00:00:00Z"},  # 不接受用戶端時間
        {"user_id": str(uuid.uuid4())},
    ],
)
def test_record_rejects_invalid_body(
    api: TestClient, db_engine: Engine, alice: dict[str, str], overrides: dict[str, Any]
) -> None:
    r = api.post(CON, json=grant_body(**overrides), headers=alice)
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "validation_error"
    assert records(db_engine) == []


def test_withdraw_unknown_purpose_is_422(api: TestClient, alice: dict[str, str]) -> None:
    assert api.post(f"{CON}/marketing/withdraw", headers=alice).status_code == 422


def test_consents_are_isolated_per_user(
    api: TestClient, db_engine: Engine, alice: dict[str, str], mallory: dict[str, str]
) -> None:
    api.post(CON, json=grant_body(), headers=alice)
    # mallory 看不到 alice 的同意，也撤回不了。
    assert status_of(api, mallory)["granted"] is False
    api.post(f"{CON}/{PURPOSE}/withdraw", headers=mallory)
    assert status_of(api, alice)["granted"] is True
    alice_id = user_id_of(db_engine, "oidc|alice")
    assert [r.withdrawn_at for r in records(db_engine, alice_id)] == [None]


# --- 只新增（資料庫層）---


def test_consent_records_are_append_only(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    api.post(CON, json=grant_body(), headers=alice)
    (row,) = records(db_engine)
    forbidden = [
        "UPDATE consent_records SET granted = false",
        "UPDATE consent_records SET recorded_at = now() - interval '1 day'",
        "UPDATE consent_records SET policy_version = 'x'",
        f"UPDATE consent_records SET user_id = '{uuid.uuid4()}'",
        "DELETE FROM consent_records",
    ]
    for statement in forbidden:
        with db_engine.connect() as conn, pytest.raises(DBAPIError):
            conn.execute(text(statement))
    with db_engine.begin() as conn:
        conn.execute(text("UPDATE consent_records SET withdrawn_at = now()"))
    with db_engine.connect() as conn, pytest.raises(DBAPIError):
        conn.execute(text("UPDATE consent_records SET withdrawn_at = now() + interval '1 day'"))
    assert len(records(db_engine)) == 1
    assert records(db_engine)[0].id == row.id


# --- 刪除帳號 ---


def _seed_user_data(
    api: TestClient, engine: Engine, headers: dict[str, str], subject: str
) -> uuid.UUID:
    api.post(FAV, json={"pose_slug": "beach-look-back"}, headers=headers)
    api.post(FAV, json={"pose_slug": "cafe-hair-tuck"}, headers=headers)
    started = datetime.now(UTC) - timedelta(minutes=10)
    created = api.post(
        SES,
        json={
            "client_session_id": str(uuid.uuid4()),
            "pose_slug": "beach-look-back",
            "scene_slug": "beach",
            "started_at": started.isoformat(),
            "photo_count": 2,
            "used_countdown": True,
        },
        headers=headers,
    )
    assert created.status_code == 201
    api.post(CON, json=grant_body(), headers=headers)
    api.post(CON, json=grant_body(purpose="product_improvement", granted=False), headers=headers)
    user_id = user_id_of(engine, subject)
    assert user_id is not None
    session_id = uuid.UUID(created.json()["id"])
    with Session(engine) as db:
        db.add(UserPreference(user_id=user_id))
        db.add(PhotoRecord(session_id=session_id))
        db.add(Recommendation(user_id=user_id, session_id=session_id))
        db.commit()
    return user_id


def _count(engine: Engine, model: Any, *conditions: Any) -> int:
    with Session(engine) as db:
        return int(db.scalar(select(func.count()).select_from(model).where(*conditions)) or 0)


def test_delete_account_removes_all_user_data(
    api: TestClient, db_engine: Engine, alice: dict[str, str], mallory: dict[str, str]
) -> None:
    alice_id = _seed_user_data(api, db_engine, alice, "oidc|alice")
    mallory_id = _seed_user_data(api, db_engine, mallory, "oidc|mallory")
    alice_ref = records(db_engine, alice_id)[0].subject_ref

    r = api.delete(ME, headers=alice)
    assert r.status_code == 204
    assert r.content == b""

    # alice 的資料全部查不到。
    assert user_id_of(db_engine, "oidc|alice") is None
    assert _count(db_engine, User, User.id == alice_id) == 0
    assert _count(db_engine, Favorite, Favorite.user_id == alice_id) == 0
    assert _count(db_engine, CaptureSession, CaptureSession.user_id == alice_id) == 0
    assert _count(db_engine, UserPreference, UserPreference.user_id == alice_id) == 0
    assert _count(db_engine, Recommendation, Recommendation.user_id == alice_id) == 0
    assert _count(db_engine, ConsentRecord, ConsentRecord.user_id == alice_id) == 0
    # 沒有留下無主的 session、照片紀錄或推薦（DB-06）。
    assert _count(db_engine, CaptureSession, CaptureSession.user_id.is_(None)) == 0
    assert _count(db_engine, PhotoRecord) == 1  # 只剩 mallory 的
    assert _count(db_engine, Recommendation, Recommendation.user_id.is_(None)) == 0

    # 同意紀錄只留假名化的舉證：沒有 user_id，有效同意都已撤回。
    orphaned = [r for r in records(db_engine) if r.user_id is None]
    assert {r.subject_ref for r in orphaned} == {alice_ref}
    assert len(orphaned) == 2
    assert all(r.withdrawn_at is not None for r in orphaned if r.granted)

    # mallory 的資料不受影響。
    assert _count(db_engine, Favorite, Favorite.user_id == mallory_id) == 2
    assert _count(db_engine, CaptureSession, CaptureSession.user_id == mallory_id) == 1
    assert status_of(api, mallory)["granted"] is True

    # 同一個 token 再呼叫 API：是全新的空帳號，看不到舊資料。
    assert api.get(FAV, headers=alice).json() == {"items": []}
    assert api.get(SES, headers=alice).json() == {"items": [], "next_cursor": None}
    fresh = api.get(CON, headers=alice).json()["items"]
    assert all(not i["granted"] and i["recorded_at"] is None for i in fresh)
    new_id = user_id_of(db_engine, "oidc|alice")
    assert new_id is not None and new_id != alice_id


def test_delete_account_with_no_data(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    assert api.delete(ME, headers=alice).status_code == 204
    assert user_id_of(db_engine, "oidc|alice") is None


def test_consent_and_account_endpoints_are_sensitive() -> None:
    """同意與刪帳號端點標 @sensitive：Redis 不可用時速率限制 fail-closed。"""
    from app.rate_limit import is_sensitive
    from app.routers import account, consents

    endpoints = [
        consents.list_consents,
        consents.record_consent,
        consents.withdraw_consent,
        account.delete_me,
    ]
    assert all(is_sensitive(endpoint) for endpoint in endpoints)
