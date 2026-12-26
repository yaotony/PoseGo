"""目前使用者與使用者資源過濾（IDOR）的整合測試，需要 PostgreSQL（見 conftest）。"""

import uuid
from collections.abc import Iterator
from pathlib import Path
from typing import Any

import pytest
from alembic import command
from alembic.config import Config
from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import Engine, create_engine, func, select
from sqlalchemy.orm import Session, sessionmaker

from app.auth import get_token_verifier
from app.db.models import CaptureSession, User
from app.db.session import get_db_session
from app.settings import APPLE_ISSUER
from tests.conftest import (
    TEST_ISSUER,
    TEST_KID,
    JwksServer,
    TokenFactory,
    bearer,
    make_multi_verifier,
)

GOOGLE_ISSUER = "https://accounts.google.com"
GOOGLE_AUDIENCE = "web-client-id.test.invalid"
APPLE_AUDIENCE = "invalid.test.posego"

BACKEND_DIR = Path(__file__).resolve().parents[1]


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
def db_client(app: FastAPI, client: TestClient, db_engine: Engine) -> TestClient:
    factory = sessionmaker(bind=db_engine, expire_on_commit=False)

    def override() -> Iterator[Session]:
        with factory() as session:
            yield session

    app.dependency_overrides[get_db_session] = override
    return client


@pytest.fixture
def multi_client(
    app: FastAPI, db_client: TestClient, jwks_server: JwksServer, signing_key: Any
) -> TestClient:
    """以 Google（含 alias）＋ Apple 兩個提供者驗證的 client（測試金鑰，不連外部）。"""
    jwks_server.set_keys("/google.json", [(signing_key, TEST_KID)])
    jwks_server.set_keys("/apple.json", [(signing_key, TEST_KID)])
    verifier = make_multi_verifier(
        issuer=f"{GOOGLE_ISSUER},accounts.google.com",
        audience=GOOGLE_AUDIENCE,
        jwks_url=jwks_server.url("/google.json"),
        apple_audience=APPLE_AUDIENCE,
        apple_jwks_url=jwks_server.url("/apple.json"),
    )
    app.dependency_overrides[get_token_verifier] = lambda: verifier
    return db_client


def _user_id(client: TestClient, token: str) -> uuid.UUID:
    r = client.get("/_test/me", headers=bearer(token))
    assert r.status_code == 200, r.text
    return uuid.UUID(r.json()["id"])


def _add_session(engine: Engine, user_id: uuid.UUID) -> uuid.UUID:
    with Session(engine) as db:
        row = CaptureSession(user_id=user_id)
        db.add(row)
        db.commit()
        return row.id


def test_first_request_provisions_user_once(
    db_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    first = _user_id(db_client, make_token("oidc|alice"))
    second = _user_id(db_client, make_token("oidc|alice"))
    assert first == second
    with Session(db_engine) as db:
        user = db.scalars(select(User).where(User.auth_subject == "oidc|alice")).one()
        assert user.id == first
        assert user.auth_issuer == TEST_ISSUER
        assert user.status == "active"
        # 不從 token 存 email 等個資。
        assert user.email is None
        assert db.scalar(select(func.count()).select_from(User)) == 1


@pytest.mark.parametrize("status", ["suspended", "deleted"])
def test_inactive_user_gets_403(
    db_client: TestClient, db_engine: Engine, make_token: TokenFactory, status: str
) -> None:
    token = make_token("oidc|bob")
    user_id = _user_id(db_client, token)
    with Session(db_engine) as db:
        db.get_one(User, user_id).status = status
        db.commit()
    r = db_client.get("/_test/me", headers=bearer(token))
    assert r.status_code == 403
    body = r.json()
    assert set(body) == {"error"}
    assert body["error"]["code"] == "account_inactive"
    assert body["error"]["request_id"] == r.headers["X-Request-ID"]


def test_owner_can_read_own_session(
    db_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    alice = make_token("oidc|alice")
    session_id = _add_session(db_engine, _user_id(db_client, alice))
    r = db_client.get(f"/_test/sessions/{session_id}", headers=bearer(alice))
    assert r.status_code == 200
    assert r.json()["id"] == str(session_id)


def test_other_users_session_is_404(
    db_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    alice = make_token("oidc|alice")
    mallory = make_token("oidc|mallory")
    alice_session = _add_session(db_engine, _user_id(db_client, alice))
    _user_id(db_client, mallory)

    r = db_client.get(f"/_test/sessions/{alice_session}", headers=bearer(mallory))
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "not_found"
    # 與真的不存在的 id 回應相同，不透露資源是否存在。
    missing = db_client.get(f"/_test/sessions/{uuid.uuid4()}", headers=bearer(mallory))
    assert missing.status_code == 404
    assert missing.json()["error"]["message"] == r.json()["error"]["message"]


def test_session_without_token_is_401(db_client: TestClient, db_engine: Engine) -> None:
    with Session(db_engine) as db:
        owner = User(auth_issuer=TEST_ISSUER, auth_subject="oidc|carol")
        db.add(owner)
        db.commit()
        owner_id = owner.id
    session_id = _add_session(db_engine, owner_id)
    r = db_client.get(f"/_test/sessions/{session_id}")
    assert r.status_code == 401


def test_list_only_returns_own_sessions(
    db_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    alice = make_token("oidc|alice")
    bob = make_token("oidc|bob")
    alice_id = _user_id(db_client, alice)
    bob_id = _user_id(db_client, bob)
    alice_sessions = {str(_add_session(db_engine, alice_id)) for _ in range(2)}
    bob_sessions = {str(_add_session(db_engine, bob_id))}
    _add_session_without_owner(db_engine)

    assert set(db_client.get("/_test/sessions", headers=bearer(alice)).json()) == alice_sessions
    assert set(db_client.get("/_test/sessions", headers=bearer(bob)).json()) == bob_sessions


def _add_session_without_owner(engine: Engine) -> None:
    # sessions.user_id 可為 NULL（刪帳號後 SET NULL），不得被任何人看到。
    with Session(engine) as db:
        db.add(CaptureSession(user_id=None))
        db.commit()


# --- 多個 OIDC 提供者（issue #64）：使用者以 (issuer, sub) 識別 ---


def test_same_subject_under_different_issuers_is_two_users(
    multi_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    google = make_token("shared-sub", issuer=GOOGLE_ISSUER, audience=GOOGLE_AUDIENCE)
    apple = make_token("shared-sub", issuer=APPLE_ISSUER, audience=APPLE_AUDIENCE)
    google_id = _user_id(multi_client, google)
    apple_id = _user_id(multi_client, apple)
    assert google_id != apple_id
    with Session(db_engine) as db:
        rows = db.execute(select(User.auth_issuer, User.auth_subject))
        assert sorted(tuple(r) for r in rows) == sorted(
            [(APPLE_ISSUER, "shared-sub"), (GOOGLE_ISSUER, "shared-sub")]
        )


def test_first_login_stores_canonical_issuer_and_no_personal_data(
    multi_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    token = make_token(
        "000123.abc.0123",
        issuer=APPLE_ISSUER,
        audience=APPLE_AUDIENCE,
        extra_claims={"email": "someone@example.invalid", "name": "Someone"},
    )
    user_id = _user_id(multi_client, token)
    with Session(db_engine) as db:
        user = db.get_one(User, user_id)
        assert user.auth_issuer == APPLE_ISSUER
        assert user.auth_subject == "000123.abc.0123"
        # 不從 token 存 email、姓名。
        assert user.email is None
        assert user.display_name is None


def test_google_issuer_aliases_map_to_same_user(
    multi_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    canonical = make_token("1234567890", issuer=GOOGLE_ISSUER, audience=GOOGLE_AUDIENCE)
    alias = make_token("1234567890", issuer="accounts.google.com", audience=GOOGLE_AUDIENCE)
    assert _user_id(multi_client, alias) == _user_id(multi_client, canonical)
    with Session(db_engine) as db:
        assert db.scalar(select(func.count()).select_from(User)) == 1
        user = db.scalars(select(User)).one()
        assert user.auth_issuer == GOOGLE_ISSUER
