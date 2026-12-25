"""SQLAlchemy engine 與 session 工廠。連線字串來自 settings 的 DATABASE_URL（postgresql+psycopg://）。"""

from collections.abc import Iterator
from functools import lru_cache

from sqlalchemy import Engine, create_engine
from sqlalchemy.orm import Session, sessionmaker

from app.settings import get_settings


def create_db_engine(database_url: str) -> Engine:
    """建立 engine；pool_pre_ping 讓失效連線在取用前被換掉。"""
    return create_engine(database_url, pool_pre_ping=True)


def create_session_factory(engine: Engine) -> sessionmaker[Session]:
    return sessionmaker(bind=engine, expire_on_commit=False)


@lru_cache
def get_engine() -> Engine:
    return create_db_engine(get_settings().database_url)


@lru_cache
def get_session_factory() -> sessionmaker[Session]:
    return create_session_factory(get_engine())


def get_db_session() -> Iterator[Session]:
    """FastAPI 依賴：每個請求一個 session，結束時關閉；commit 由呼叫端決定。"""
    with get_session_factory()() as session:
        yield session
