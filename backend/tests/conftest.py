import io
import logging
import os

# 必須在 import app 之前注入假設定值（不連真實資料庫）。
os.environ.setdefault("DATABASE_URL", "postgresql+psycopg://u:secret-pw@db.invalid:5432/x")
os.environ.setdefault("REDIS_URL", "redis://:secret-redis-pw@cache.invalid:6379/0")
# OIDC：測試金鑰在下方 fixture 動態產生，verifier 以 dependency_overrides 換掉，不連任何外部提供者。
os.environ.setdefault("OIDC_ISSUER", "https://issuer.test.invalid/")
os.environ.setdefault("OIDC_AUDIENCE", "posego-api-test")
os.environ.setdefault("OIDC_JWKS_URL", "https://issuer.test.invalid/jwks.json")

import json  # noqa: E402
import threading  # noqa: E402
import uuid  # noqa: E402
from collections.abc import Callable, Iterator  # noqa: E402
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer  # noqa: E402
from pathlib import Path  # noqa: E402
from typing import Annotated, Any  # noqa: E402

import fakeredis  # noqa: E402
import pytest  # noqa: E402
from cryptography.hazmat.primitives.asymmetric import rsa  # noqa: E402
from fastapi import APIRouter, Depends, FastAPI, Request  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from pydantic import BaseModel  # noqa: E402
from sqlalchemy import select  # noqa: E402
from sqlalchemy.orm import Session  # noqa: E402

from app.auth import (  # noqa: E402
    CurrentUser,
    TokenClaims,
    TokenVerifier,
    get_owned_or_404,
    get_token_claims,
    get_token_verifier,
    key_resolver_for,
    public,
    scope_to_user,
)
from app.checks import DependencyChecks, get_dependency_checks  # noqa: E402
from app.db.models import CaptureSession  # noqa: E402
from app.db.session import get_db_session  # noqa: E402
from app.logging_config import APP_LOGGER, JsonFormatter  # noqa: E402
from app.main import app as real_app  # noqa: E402
from app.rate_limit import RateLimiter, get_rate_limiter, sensitive  # noqa: E402
from scripts.dev_auth import generate_rsa_key, mint_token, public_jwk  # noqa: E402

TEST_ISSUER = os.environ["OIDC_ISSUER"]
TEST_AUDIENCE = os.environ["OIDC_AUDIENCE"]
TEST_KID = "test-key-1"


class _Body(BaseModel):
    name: str
    age: int


@pytest.fixture(scope="session")
def app() -> FastAPI:
    # 只在測試用的 app 上加探針路由，不影響正式路由（check_openapi 用的是全新的 create_app()）。
    @real_app.post("/_test/validate")
    @public
    def validate(body: _Body) -> dict[str, str]:
        return {"name": body.name}

    @real_app.get("/_test/boom")
    @public
    def boom() -> None:
        raise RuntimeError("secret-trace-detail token=abc123")

    # 刻意不加任何授權註記：證明新端點預設需要登入。
    @real_app.get("/_test/whoami")
    def whoami(request: Request) -> dict[str, str]:
        claims = request.state.auth_claims
        assert isinstance(claims, TokenClaims)
        return {"sub": claims.subject}

    @real_app.get("/_test/claims")
    def claims_probe(claims: Annotated[TokenClaims, Depends(get_token_claims)]) -> dict[str, str]:
        return {"sub": claims.subject}

    # 使用者資源探針（IDOR 測試用）：以 sessions 表示範 get_owned_or_404 與 scope_to_user。
    @real_app.get("/_test/me")
    def me(user: CurrentUser) -> dict[str, str]:
        return {"id": str(user.id), "status": user.status}

    @real_app.get("/_test/sessions")
    def list_sessions(
        user: CurrentUser, db: Annotated[Session, Depends(get_db_session)]
    ) -> list[str]:
        stmt = scope_to_user(select(CaptureSession), CaptureSession, user)
        return [str(s.id) for s in db.scalars(stmt.order_by(CaptureSession.started_at))]

    @real_app.get("/_test/sessions/{session_id}")
    def get_session(
        session_id: uuid.UUID, user: CurrentUser, db: Annotated[Session, Depends(get_db_session)]
    ) -> dict[str, str]:
        found = get_owned_or_404(db, CaptureSession, session_id, user)
        return {"id": str(found.id), "user_id": str(found.user_id)}

    # 敏感端點探針（速率限制 fail-closed 測試用）：需要登入與公開各一個。
    @real_app.post("/_test/sensitive")
    @sensitive
    def sensitive_probe(
        claims: Annotated[TokenClaims, Depends(get_token_claims)],
    ) -> dict[str, str]:
        return {"sub": claims.subject}

    @real_app.post("/_test/sensitive-public")
    @public
    @sensitive
    def sensitive_public_probe() -> dict[str, str]:
        return {"ok": "yes"}

    # 經 include_router 掛上的新路由同樣預設需要登入。
    probe_router = APIRouter()

    @probe_router.get("/_test/router-probe")
    def router_probe() -> dict[str, str]:
        return {"ok": "yes"}

    real_app.include_router(probe_router, prefix="/api/v1")

    real_app.openapi_schema = None
    return real_app


# --- 測試用簽章金鑰（每次測試執行動態產生，不放任何真實金鑰）---


@pytest.fixture(scope="session")
def signing_key() -> rsa.RSAPrivateKey:
    return generate_rsa_key()


def _jwks_document(key: rsa.RSAPrivateKey) -> bytes:
    return json.dumps({"keys": [public_jwk(key, TEST_KID)]}).encode()


@pytest.fixture(scope="session")
def jwks_url(signing_key: rsa.RSAPrivateKey) -> Iterator[str]:
    """在 127.0.0.1 隨機埠提供 jwks.json，走正式的 PyJWKClient（HTTP）路徑，不連外部提供者。"""
    body = _jwks_document(signing_key)

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            if self.path != "/jwks.json":
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_: Any) -> None:
            return None

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        yield f"http://127.0.0.1:{server.server_address[1]}/jwks.json"
    finally:
        server.shutdown()
        server.server_close()


@pytest.fixture
def jwks_file_url(signing_key: rsa.RSAPrivateKey, tmp_path: Path) -> str:
    """本機開發的 file:// 路徑（scripts/dev_auth.py 產生的格式）。"""
    path = tmp_path / "jwks.json"
    path.write_bytes(_jwks_document(signing_key))
    return path.as_uri()


def make_verifier(jwks_url: str) -> TokenVerifier:
    return TokenVerifier(
        issuer=TEST_ISSUER,
        audience=TEST_AUDIENCE,
        algorithms=["RS256"],
        key_resolver=key_resolver_for(jwks_url, cache_seconds=300, timeout=2.0),
        leeway_seconds=0,
    )


TokenFactory = Callable[..., str]


@pytest.fixture
def make_token(signing_key: rsa.RSAPrivateKey) -> TokenFactory:
    def factory(subject: str = "user-a", **overrides: Any) -> str:
        options: dict[str, Any] = {
            "kid": TEST_KID,
            "issuer": TEST_ISSUER,
            "audience": TEST_AUDIENCE,
            "subject": subject,
        }
        key = overrides.pop("key", signing_key)
        options.update(overrides)
        return mint_token(key, **options)

    return factory


def bearer(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _ok(_: object) -> None:
    return None


def make_limiter(**overrides: Any) -> RateLimiter:
    """以 fakeredis 建立的速率限制器；預設額度很高，一般測試不會碰到 429。"""
    options: dict[str, Any] = {
        "enabled": True,
        "window_seconds": 60,
        "ip_limit": 10_000,
        "user_limit": 10_000,
    }
    store = overrides.pop("store", None) or fakeredis.FakeRedis()
    options.update(overrides)
    return RateLimiter(store, **options)


@pytest.fixture
def client(app: FastAPI, jwks_url: str) -> Iterator[TestClient]:
    app.dependency_overrides[get_dependency_checks] = lambda: DependencyChecks(
        database=_ok, redis=_ok
    )
    verifier = make_verifier(jwks_url)
    app.dependency_overrides[get_token_verifier] = lambda: verifier
    limiter = make_limiter()
    app.dependency_overrides[get_rate_limiter] = lambda: limiter
    with TestClient(app, raise_server_exceptions=False) as c:
        yield c
    app.dependency_overrides.clear()


@pytest.fixture
def log_stream() -> Iterator[io.StringIO]:
    stream = io.StringIO()
    handler = logging.StreamHandler(stream)
    handler.setFormatter(JsonFormatter())
    logger = logging.getLogger(APP_LOGGER)
    logger.addHandler(handler)
    yield stream
    logger.removeHandler(handler)


# --- PostgreSQL（migration 與 seed 測試用）---
# 優先使用 TEST_DATABASE_URL（需有 CREATE DATABASE 權限）；
# 未設定時用 testcontainers 起 postgres:17（隨機埠，不占用主機 5432）。
# 兩者都不可用（沒有 Docker）時，相關測試 skip，其餘測試照常執行。


@pytest.fixture(scope="session")
def postgres_admin_url() -> Iterator[str]:
    explicit = os.environ.get("TEST_DATABASE_URL")
    if explicit:
        yield explicit
        return
    try:
        from testcontainers.community.postgres import PostgresContainer

        container = PostgresContainer("postgres:17", driver="psycopg")
        container.start()
    except Exception as exc:  # 例如 Docker 不可用
        pytest.skip(f"需要 Docker 或 TEST_DATABASE_URL 才能跑 PostgreSQL 測試：{exc}")
    try:
        yield container.get_connection_url()
    finally:
        container.stop()


@pytest.fixture
def empty_database_url(postgres_admin_url: str) -> Iterator[str]:
    """每個測試一個全新的空資料庫，結束後刪除。"""
    import uuid

    from sqlalchemy import create_engine, make_url, text

    name = f"posego_test_{uuid.uuid4().hex[:12]}"
    admin = create_engine(postgres_admin_url, isolation_level="AUTOCOMMIT")
    try:
        with admin.connect() as conn:
            conn.execute(text(f'CREATE DATABASE "{name}"'))
        yield make_url(postgres_admin_url).set(database=name).render_as_string(hide_password=False)
        with admin.connect() as conn:
            conn.execute(text(f'DROP DATABASE IF EXISTS "{name}" WITH (FORCE)'))
    finally:
        admin.dispose()
