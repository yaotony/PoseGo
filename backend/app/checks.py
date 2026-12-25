"""依賴連線檢查（PostgreSQL、Redis）。失敗時只丟出例外，由呼叫端決定如何呈現。"""

from collections.abc import Callable
from dataclasses import dataclass

import psycopg
import redis

from app.settings import Settings


def check_database(settings: Settings) -> None:
    timeout = max(1, int(settings.dependency_timeout_seconds))
    with (
        psycopg.connect(settings.psycopg_dsn, connect_timeout=timeout) as conn,
        conn.cursor() as cur,
    ):
        cur.execute("SELECT 1")
        cur.fetchone()


def check_redis(settings: Settings) -> None:
    client = redis.Redis.from_url(
        settings.redis_url,
        socket_connect_timeout=settings.dependency_timeout_seconds,
        socket_timeout=settings.dependency_timeout_seconds,
    )
    try:
        if not client.ping():
            raise RuntimeError("redis ping returned falsy")
    finally:
        client.close()


@dataclass(frozen=True)
class DependencyChecks:
    database: Callable[[Settings], None]
    redis: Callable[[Settings], None]


def get_dependency_checks() -> DependencyChecks:
    """FastAPI 依賴；測試可用 dependency_overrides 換成假物件。"""
    return DependencyChecks(database=check_database, redis=check_redis)
