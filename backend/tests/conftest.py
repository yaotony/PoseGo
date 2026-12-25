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
