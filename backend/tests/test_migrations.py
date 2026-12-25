"""Alembic migration 與 seed 的整合測試（需要 PostgreSQL，見 conftest 的 postgres_admin_url）。"""

import os
import subprocess
import sys
from collections.abc import Iterator
from pathlib import Path
from typing import Any

import psycopg
import pytest
from alembic import command
from alembic.autogenerate import compare_metadata
from alembic.config import Config
from alembic.migration import MigrationContext
from sqlalchemy import Engine, create_engine, make_url, text

from app.db.models import Base
from app.seed import DEMO_POSES, PLACEHOLDER_SCHEME, SCENES, STYLES, run

BACKEND_DIR = Path(__file__).resolve().parents[1]
REFERENCE_SQL = BACKEND_DIR.parent / "database" / "001_initial_schema.sql"

EXPECTED_TABLES = {
    "users",
    "user_preferences",
    "pose_categories",
    "scenes",
    "styles",
    "poses",
    "pose_assets",
    "pose_keypoints",
    "pose_scene_mapping",
    "pose_style_mapping",
    "sessions",
    "session_participants",
    "photo_records",
    "photo_evaluations",
    "favorites",
    "recommendations",
    "subscriptions",
    "ai_usage_logs",
    "consent_records",
}


def _alembic_config(url: str) -> Config:
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.attributes["database_url"] = url
    cfg.attributes["skip_logging_config"] = True
    return cfg


@pytest.fixture
def engine(empty_database_url: str) -> Iterator[Engine]:
    eng = create_engine(empty_database_url)
    yield eng
    eng.dispose()


@pytest.fixture
def migrated_url(empty_database_url: str) -> str:
    command.upgrade(_alembic_config(empty_database_url), "head")
    return empty_database_url


def _public_tables(engine: Engine) -> set[str]:
    with engine.connect() as conn:
        rows = conn.execute(
            text("SELECT tablename FROM pg_tables WHERE schemaname = 'public'")
        ).scalars()
        return set(rows) - {"alembic_version"}


def _schema_snapshot(conn: psycopg.Connection[Any]) -> dict[str, list[tuple[Any, ...]]]:
    """欄位、約束、索引的完整描述（排除 alembic_version），用來比對兩個資料庫。"""
    columns = conn.execute(
        """
        SELECT table_name, ordinal_position, column_name, data_type,
               character_maximum_length, numeric_precision, numeric_scale,
               is_nullable, column_default
        FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name <> 'alembic_version'
        ORDER BY table_name, ordinal_position
        """
    ).fetchall()
    constraints = conn.execute(
        """
        SELECT conrelid::regclass::text, conname, contype, pg_get_constraintdef(oid)
        FROM pg_constraint
        WHERE connamespace = 'public'::regnamespace
          AND conrelid::regclass::text <> 'alembic_version'
        ORDER BY 1, 2
        """
    ).fetchall()
    indexes = conn.execute(
        """
        SELECT tablename, indexname, indexdef FROM pg_indexes
        WHERE schemaname = 'public' AND tablename <> 'alembic_version'
        ORDER BY 1, 2
        """
    ).fetchall()
    return {"columns": columns, "constraints": constraints, "indexes": indexes}


def _psycopg_dsn(url: str) -> str:
    return url.replace("postgresql+psycopg://", "postgresql://", 1)


def test_upgrade_and_downgrade_on_empty_database(empty_database_url: str, engine: Engine) -> None:
    cfg = _alembic_config(empty_database_url)

    command.upgrade(cfg, "head")
    assert _public_tables(engine) == EXPECTED_TABLES
    with engine.connect() as conn:
        assert conn.execute(text("SELECT version_num FROM alembic_version")).scalar() == "0003"
        fk_rules: dict[str, str] = dict(
            conn.execute(
                text(
                    "SELECT conname, confdeltype FROM pg_constraint "
                    "WHERE conname IN ('sessions_user_id_fkey', 'pose_assets_pose_id_fkey', "
                    "'poses_category_id_fkey', 'consent_records_user_id_fkey')"
                )
            ).all()
        )
        # a = no action, c = cascade, n = set null
        assert fk_rules == {
            "sessions_user_id_fkey": "n",
            "pose_assets_pose_id_fkey": "c",
            "poses_category_id_fkey": "n",
            "consent_records_user_id_fkey": "n",  # 0003：刪帳號不刪同意紀錄
        }
        checks = set(
            conn.execute(text("SELECT conname FROM pg_constraint WHERE contype = 'c'")).scalars()
        )
        assert {"poses_check", "users_status_check", "photo_evaluations_score_check"} <= checks
        uniques = set(
            conn.execute(text("SELECT conname FROM pg_constraint WHERE contype = 'u'")).scalars()
        )
        assert {"poses_slug_key", "pose_keypoints_pose_id_template_name_version_key"} <= uniques

    command.downgrade(cfg, "base")
    assert _public_tables(engine) == set()
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM alembic_version")).scalar() == 0

    # 可再次升級（downgrade 確實完整反向）
    command.upgrade(cfg, "head")
    assert _public_tables(engine) == EXPECTED_TABLES


def test_migration_schema_matches_reference_sql(
    postgres_admin_url: str, empty_database_url: str
) -> None:
    """初始 migration（0001）建出的 schema 與原 database/001_initial_schema.sql 完全相同。"""
    migrated_url = empty_database_url
    command.upgrade(_alembic_config(migrated_url), "0001")
    ref_name = f"{make_url(empty_database_url).database}_ref"
    admin = create_engine(postgres_admin_url, isolation_level="AUTOCOMMIT")
    try:
        with admin.connect() as conn:
            conn.execute(text(f'CREATE DATABASE "{ref_name}"'))
        ref_url = (
            make_url(postgres_admin_url)
            .set(database=ref_name)
            .render_as_string(hide_password=False)
        )
        with psycopg.connect(_psycopg_dsn(ref_url), autocommit=True) as ref:
            ref.execute(REFERENCE_SQL.read_text(encoding="utf-8"))
            expected = _schema_snapshot(ref)
        with psycopg.connect(_psycopg_dsn(migrated_url)) as mig:
            actual = _schema_snapshot(mig)
    finally:
        with admin.connect() as conn:
            conn.execute(text(f'DROP DATABASE IF EXISTS "{ref_name}" WITH (FORCE)'))
        admin.dispose()

    for key in ("columns", "constraints", "indexes"):
        assert actual[key] == expected[key], key


def test_orm_models_match_migration(migrated_url: str) -> None:
    eng = create_engine(migrated_url)
    try:
        with eng.connect() as conn:
            ctx = MigrationContext.configure(
                conn, opts={"compare_type": True, "compare_server_default": True}
            )
            diff = compare_metadata(ctx, Base.metadata)
    finally:
        eng.dispose()
    assert diff == []


def _counts(engine: Engine) -> dict[str, int]:
    tables = (
        "pose_categories",
        "scenes",
        "styles",
        "poses",
        "pose_assets",
        "pose_scene_mapping",
        "pose_style_mapping",
        "users",
    )
    with engine.connect() as conn:
        return {
            t: int(conn.execute(text(f"SELECT count(*) FROM {t}")).scalar_one()) for t in tables
        }


def test_seed_is_idempotent(migrated_url: str) -> None:
    eng = create_engine(migrated_url)
    try:
        first = run(eng)
        after_first = _counts(eng)
        second = run(eng)
        after_second = _counts(eng)

        assert first == second
        assert after_first == after_second
        assert after_first == {
            "pose_categories": 4,
            "scenes": len(SCENES),
            "styles": len(STYLES),
            "poses": len(DEMO_POSES),
            "pose_assets": len(DEMO_POSES),
            "pose_scene_mapping": sum(len(p.scenes) for p in DEMO_POSES),
            "pose_style_mapping": sum(len(p.styles) for p in DEMO_POSES),
            "users": 0,  # 不含任何使用者資料
        }
        with eng.connect() as conn:
            slugs = set(conn.execute(text("SELECT slug FROM poses")).scalars())
            assert slugs == {
                "beach-look-back",
                "wall-arms-up",
                "street-walk-turn",
                "cafe-hair-tuck",
            }
            keys = list(conn.execute(text("SELECT storage_key FROM pose_assets")).scalars())
            assert all(k.startswith(PLACEHOLDER_SCHEME) for k in keys)
            licenses = set(conn.execute(text("SELECT license_source FROM pose_assets")).scalars())
            assert all("synthetic" in lic for lic in licenses)
            for table in ("photo_records", "sessions", "consent_records", "subscriptions"):
                assert conn.execute(text(f"SELECT count(*) FROM {table}")).scalar() == 0
    finally:
        eng.dispose()


def test_seed_cli_runs_twice(migrated_url: str) -> None:
    env = {
        **os.environ,
        "DATABASE_URL": migrated_url,
        "REDIS_URL": "redis://localhost:6379/0",
        "APP_ENV": "local",
    }
    outputs = []
    for _ in range(2):
        result = subprocess.run(
            [sys.executable, "-m", "app.seed"],
            cwd=BACKEND_DIR,
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        assert result.returncode == 0, result.stderr
        outputs.append(result.stdout)
    assert outputs[0] == outputs[1]
    assert "poses: 4" in outputs[0]


def test_seed_cli_refuses_production_without_flag(migrated_url: str) -> None:
    env = {
        **os.environ,
        "DATABASE_URL": migrated_url,
        "REDIS_URL": "redis://localhost:6379/0",
        "APP_ENV": "production",
        "CONSENT_SUBJECT_KEY": "test-only-consent-subject-key-0123456789",
    }
    result = subprocess.run(
        [sys.executable, "-m", "app.seed"],
        cwd=BACKEND_DIR,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert result.returncode == 2
    eng = create_engine(migrated_url)
    try:
        assert _counts(eng)["poses"] == 0
    finally:
        eng.dispose()


def test_0002_backfills_favorite_slug_and_downgrades(
    empty_database_url: str, engine: Engine
) -> None:
    """0002 把既有收藏的 pose_slug 由 poses.slug 回填；downgrade 只保留對得上姿勢庫的收藏。"""
    cfg = _alembic_config(empty_database_url)
    command.upgrade(cfg, "0001")
    with engine.begin() as conn:
        user_id = conn.execute(
            text("INSERT INTO users (auth_subject) VALUES ('oidc|m') RETURNING id")
        ).scalar_one()
        pose_id = conn.execute(
            text(
                "INSERT INTO poses (slug, name, description) "
                "VALUES ('old-pose', 'n', 'd') RETURNING id"
            )
        ).scalar_one()
        conn.execute(
            text("INSERT INTO favorites (user_id, pose_id) VALUES (:u, :p)"),
            {"u": user_id, "p": pose_id},
        )

    command.upgrade(cfg, "0002")
    with engine.begin() as conn:
        assert conn.execute(text("SELECT pose_slug FROM favorites")).scalar_one() == "old-pose"
        # 新收藏不需要 pose_id。
        conn.execute(
            text("INSERT INTO favorites (user_id, pose_slug) VALUES (:u, 'app-only-pose')"),
            {"u": user_id},
        )

    command.downgrade(cfg, "0001")
    with engine.connect() as conn:
        rows = conn.execute(text("SELECT pose_id FROM favorites")).scalars().all()
        assert rows == [pose_id]


def test_0003_migrates_existing_consent_records(empty_database_url: str, engine: Engine) -> None:
    """0003 套用到既有資料：舊紀錄標成 legacy 並回填 subject_ref，重複的有效同意只留最新一筆。"""
    import hashlib
    import hmac

    from app.settings import LOCAL_DEV_CONSENT_SUBJECT_KEY

    cfg = _alembic_config(empty_database_url)
    command.upgrade(cfg, "0002")
    with engine.begin() as conn:
        user_id = conn.execute(
            text("INSERT INTO users (auth_subject) VALUES ('oidc|legacy') RETURNING id")
        ).scalar_one()
        for purpose, granted, recorded, withdrawn in (
            ("cloud_photo_critique", True, "2026-01-01", None),
            ("cloud_photo_critique", True, "2026-02-01", None),  # 舊 schema 允許重複有效同意
            ("free text purpose", False, "2026-03-01", "2026-03-02"),  # 舊 schema 允許任意值
        ):
            conn.execute(
                text(
                    "INSERT INTO consent_records "
                    "(user_id, purpose, policy_version, granted, recorded_at, withdrawn_at) "
                    "VALUES (:u, :p, 'v0', :g, :r, :w)"
                ),
                {"u": user_id, "p": purpose, "g": granted, "r": recorded, "w": withdrawn},
            )

    command.upgrade(cfg, "0003")
    expected_ref = hmac.new(
        LOCAL_DEV_CONSENT_SUBJECT_KEY.encode(), b"oidc|legacy", hashlib.sha256
    ).hexdigest()
    with engine.connect() as conn:
        rows = conn.execute(
            text(
                "SELECT purpose, source, subject_ref, withdrawn_at IS NULL AS active "
                "FROM consent_records ORDER BY recorded_at"
            )
        ).all()
    assert [(r.purpose, r.source, r.subject_ref) for r in rows] == [
        ("cloud_photo_critique", "legacy", expected_ref),
        ("cloud_photo_critique", "legacy", expected_ref),
        ("free text purpose", "legacy", expected_ref),
    ]
    # 較舊的重複同意被撤回，只留最新一筆有效。
    assert [r.active for r in rows] == [False, True, False]

    # 刪除使用者：同意紀錄留下（user_id 為 NULL），不再連帶刪除。
    with engine.begin() as conn:
        conn.execute(text("DELETE FROM users WHERE id = :u"), {"u": user_id})
        assert (
            conn.execute(
                text("SELECT count(*) FROM consent_records WHERE user_id IS NULL")
            ).scalar_one()
            == 3
        )

    # downgrade 回 0002：帳號已刪除的紀錄無法放回 NOT NULL 的 user_id，會被移除。
    command.downgrade(cfg, "0002")
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM consent_records")).scalar_one() == 0
