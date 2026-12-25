import io
import logging
import os

# 必須在 import app 之前注入假設定值（不連真實資料庫）。
os.environ.setdefault("DATABASE_URL", "postgresql+psycopg://u:secret-pw@db.invalid:5432/x")
os.environ.setdefault("REDIS_URL", "redis://:secret-redis-pw@cache.invalid:6379/0")

from collections.abc import Iterator  # noqa: E402

import pytest  # noqa: E402
from fastapi import FastAPI  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from pydantic import BaseModel  # noqa: E402

from app.checks import DependencyChecks, get_dependency_checks  # noqa: E402
from app.logging_config import APP_LOGGER, JsonFormatter  # noqa: E402
from app.main import app as real_app  # noqa: E402


class _Body(BaseModel):
    name: str
    age: int


@pytest.fixture(scope="session")
def app() -> FastAPI:
    # 只在測試用的 app 上加探針路由，不影響正式路由。
    @real_app.post("/_test/validate")
    def validate(body: _Body) -> dict[str, str]:
        return {"name": body.name}

    @real_app.get("/_test/boom")
    def boom() -> None:
        raise RuntimeError("secret-trace-detail token=abc123")

    return real_app


def _ok(_: object) -> None:
    return None


@pytest.fixture
def client(app: FastAPI) -> Iterator[TestClient]:
    app.dependency_overrides[get_dependency_checks] = lambda: DependencyChecks(
        database=_ok, redis=_ok
    )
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
