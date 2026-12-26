"""資料保存期限：設定驗證、清除超期 session、排程用的 CLI（清除部分需要 PostgreSQL）。"""

import os
import subprocess
import sys
import uuid
from collections.abc import Iterator
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Any

import pytest
from alembic import command
from alembic.config import Config
from pydantic import ValidationError
from sqlalchemy import Engine, create_engine, func, select
from sqlalchemy.orm import Session

from app.db.models import CaptureSession, PhotoRecord, User
from app.retention import purge_expired_sessions
from tests.conftest import TEST_AUDIENCE, TEST_ISSUER

BACKEND_DIR = Path(__file__).resolve().parents[1]
NOW = datetime(2026, 12, 25, 12, 0, tzinfo=UTC)


def _settings(**overrides: Any) -> Any:
    from app.settings import Settings

    values: dict[str, Any] = {
        "database_url": "postgresql+psycopg://u:p@db.invalid/x",
        "redis_url": "redis://cache.invalid:6379/0",
        "oidc_issuer": TEST_ISSUER,
        "oidc_audience": TEST_AUDIENCE,
        "oidc_jwks_url": "https://issuer.test.invalid/jwks.json",
        "_env_file": None,
    }
    values.update(overrides)
    return Settings(**values)


# --- 設定 ---


def test_retention_days_default_and_override() -> None:
    assert _settings().data_retention_days == 365
    assert _settings(data_retention_days=30).data_retention_days == 30


@pytest.mark.parametrize("days", [0, -1, 3651])
def test_retention_days_out_of_range_is_rejected(days: int) -> None:
    with pytest.raises(ValidationError):
        _settings(data_retention_days=days)


def test_consent_subject_key_required_outside_local() -> None:
    assert _settings().consent_subject_secret  # local 有開發用預設值
    with pytest.raises(ValidationError):
        _settings(app_env="production")
    key = "k" * 32
    assert _settings(app_env="production", consent_subject_key=key).consent_subject_secret == (
        key.encode()
    )


def test_consent_subject_key_too_short_is_rejected() -> None:
    with pytest.raises(ValidationError):
        _settings(consent_subject_key="short")


# --- 清除 ---


@pytest.fixture
def db_engine(empty_database_url: str) -> Iterator[Engine]:
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.attributes["database_url"] = empty_database_url
    cfg.attributes["skip_logging_config"] = True
    command.upgrade(cfg, "head")
    engine = create_engine(empty_database_url)
    yield engine
    engine.dispose()


def _add_session(db: Session, user_id: uuid.UUID | None, age_days: float) -> uuid.UUID:
    row = CaptureSession(
        user_id=user_id,
        started_at=NOW - timedelta(days=age_days),
        pose_slug="beach-look-back",
        scene_slug="beach",
        photo_count=1,
        client_session_id=uuid.uuid4(),
    )
    db.add(row)
    db.flush()
    db.add(PhotoRecord(session_id=row.id))
    return row.id


@pytest.fixture
def seeded(db_engine: Engine) -> dict[str, uuid.UUID]:
    with Session(db_engine) as db:
        user = User(auth_issuer="https://issuer.test.invalid/", auth_subject="oidc|alice")
        db.add(user)
        db.flush()
        ids = {
            "old": _add_session(db, user.id, 31),
            "orphan_old": _add_session(db, None, 400),
            "edge": _add_session(db, user.id, 29.9),
            "new": _add_session(db, user.id, 1),
        }
        db.commit()
    return ids


def _remaining(engine: Engine) -> set[uuid.UUID]:
    with Session(engine) as db:
        return set(db.scalars(select(CaptureSession.id)))


def test_purge_deletes_only_expired_sessions(
    db_engine: Engine, seeded: dict[str, uuid.UUID]
) -> None:
    with Session(db_engine) as db:
        assert purge_expired_sessions(db, days=30, now=NOW, dry_run=True) == 2
    assert len(_remaining(db_engine)) == 4  # dry run 不刪

    with Session(db_engine) as db:
        assert purge_expired_sessions(db, days=30, now=NOW) == 2
    assert _remaining(db_engine) == {seeded["edge"], seeded["new"]}
    with Session(db_engine) as db:
        # 照片紀錄隨 session 一併刪除，沒有留下無主資料。
        assert db.scalar(select(func.count()).select_from(PhotoRecord)) == 2

    with Session(db_engine) as db:  # 可重複執行
        assert purge_expired_sessions(db, days=30, now=NOW) == 0


def test_retention_cli_uses_configured_days(
    db_engine: Engine, empty_database_url: str, seeded: dict[str, uuid.UUID]
) -> None:
    env = {
        **os.environ,
        "DATABASE_URL": empty_database_url,
        "APP_ENV": "local",
        # 以真實時鐘計算：seeded 的時間以 2026-12-25 為準，取足夠大的天數只刪 400 天前那筆。
        "DATA_RETENTION_DAYS": str((datetime.now(UTC) - NOW).days + 100),
    }

    def run(*args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, "-m", "app.retention", *args],
            cwd=BACKEND_DIR,
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )

    dry = run("--dry-run")
    assert dry.returncode == 0, dry.stderr
    assert "sessions would delete: 1" in dry.stdout
    assert len(_remaining(db_engine)) == 4

    result = run()
    assert result.returncode == 0, result.stderr
    assert f"retention_days: {env['DATA_RETENTION_DAYS']}" in result.stdout
    assert "sessions deleted: 1" in result.stdout
    assert seeded["orphan_old"] not in _remaining(db_engine)
    assert len(_remaining(db_engine)) == 3
