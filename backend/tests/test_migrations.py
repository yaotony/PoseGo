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


@pytest.fixture
def initial_revision_url(empty_database_url: str) -> str:
    """只升到 0001（database/001_initial_schema.sql 對應的初始 schema）。"""
    command.upgrade(_alembic_config(empty_database_url), "0001")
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
        assert conn.execute(text("SELECT version_num FROM alembic_version")).scalar() == "0006"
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
            "consent_records_user_id_fkey": "n",  # 0004：刪帳號不刪同意紀錄
        }
        checks = set(
            conn.execute(text("SELECT conname FROM pg_constraint WHERE contype = 'c'")).scalars()
        )
        assert {
            "poses_check",
            "poses_gender_check",
            "poses_framing_check",
            "users_status_check",
            "users_auth_identity_check",
            "photo_evaluations_score_check",
        } <= checks
        uniques = set(
            conn.execute(text("SELECT conname FROM pg_constraint WHERE contype = 'u'")).scalars()
        )
        assert {
            "poses_slug_key",
            "pose_keypoints_pose_id_template_name_version_key",
            "users_auth_issuer_auth_subject_key",
        } <= uniques
        assert "users_auth_subject_key" not in uniques

    command.downgrade(cfg, "base")
    assert _public_tables(engine) == set()
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM alembic_version")).scalar() == 0

    # 可再次升級（downgrade 確實完整反向）
    command.upgrade(cfg, "head")
    assert _public_tables(engine) == EXPECTED_TABLES


def test_migration_schema_matches_reference_sql(
    postgres_admin_url: str, initial_revision_url: str, empty_database_url: str
) -> None:
    """migration 0001 的 schema 與原 database/001_initial_schema.sql 逐欄、逐約束、逐索引相同。"""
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
        with psycopg.connect(_psycopg_dsn(initial_revision_url)) as mig:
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
            assert slugs == {p.slug for p in DEMO_POSES}
            assert len(slugs) == 32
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
    assert "poses: 32" in outputs[0]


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


def test_0002_upgrades_existing_data_and_seed_converges(initial_revision_url: str) -> None:
    """既有資料庫（0001、舊 seed 的 4 式、city-street、.png 佔位圖）升級後再 seed，收斂到 32 式。"""
    eng = create_engine(initial_revision_url)
    try:
        with eng.begin() as conn:
            conn.execute(
                text("INSERT INTO pose_categories (slug, name) VALUES ('solo', '一人姿勢')")
            )
            conn.execute(text("INSERT INTO scenes (slug, name) VALUES ('city-street', '城市')"))
            conn.execute(text("INSERT INTO styles (slug, name) VALUES ('playful', '俏皮')"))
            conn.execute(
                text(
                    "INSERT INTO poses (slug, name, description, status, difficulty) "
                    "VALUES ('wall-arms-up', '靠牆張手', '舊描述', 'published', 'beginner')"
                )
            )
            conn.execute(
                text(
                    "INSERT INTO pose_assets (pose_id, asset_type, storage_key, license_source) "
                    "SELECT id, 'human_demo_image', 'placeholder://poses/wall-arms-up.png', 'x' "
                    "FROM poses"
                )
            )
            conn.execute(
                text(
                    "INSERT INTO pose_scene_mapping (pose_id, scene_id, relevance) "
                    "SELECT p.id, s.id, 4 FROM poses p, scenes s"
                )
            )

        command.upgrade(_alembic_config(initial_revision_url), "head")
        with eng.connect() as conn:
            row = conn.execute(text("SELECT gender, framing FROM poses")).one()
            assert tuple(row) == ("any", None)  # 既有列取預設值，不需補資料就能升級
            assert conn.execute(text("SELECT slug FROM scenes")).scalars().all() == ["city"]
            key = conn.execute(text("SELECT storage_key FROM pose_assets")).scalar_one()
            assert key == "placeholder://poses/wall-arms-up.jpg"

        run(eng)
        run(eng)
        with eng.connect() as conn:
            assert conn.execute(text("SELECT count(*) FROM poses")).scalar() == 32
            assert conn.execute(text("SELECT count(*) FROM scenes")).scalar() == len(SCENES)
            # 舊資料列被更新而不是重複：每式一個主要場景、一張示範圖。
            assert conn.execute(text("SELECT count(*) FROM pose_scene_mapping")).scalar() == 32
            assert conn.execute(text("SELECT count(*) FROM pose_assets")).scalar() == 32
            gender, framing, name = conn.execute(
                text("SELECT gender, framing, name FROM poses WHERE slug = 'wall-arms-up'")
            ).one()
            assert (gender, framing, name) == ("male", "full", "靠牆張手")
    finally:
        eng.dispose()


def test_0003_backfills_favorite_slug_and_downgrades(
    empty_database_url: str, engine: Engine
) -> None:
    """0003 把既有收藏的 pose_slug 由 poses.slug 回填；downgrade 只保留對得上姿勢庫的收藏。"""
    cfg = _alembic_config(empty_database_url)
    command.upgrade(cfg, "0002")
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

    command.upgrade(cfg, "0003")
    with engine.begin() as conn:
        assert conn.execute(text("SELECT pose_slug FROM favorites")).scalar_one() == "old-pose"
        # 新收藏不需要 pose_id。
        conn.execute(
            text("INSERT INTO favorites (user_id, pose_slug) VALUES (:u, 'app-only-pose')"),
            {"u": user_id},
        )

    command.downgrade(cfg, "0002")
    with engine.connect() as conn:
        rows = conn.execute(text("SELECT pose_id FROM favorites")).scalars().all()
        assert rows == [pose_id]


def test_0004_migrates_existing_consent_records(empty_database_url: str, engine: Engine) -> None:
    """0004 套用到既有資料：舊紀錄標成 legacy 並回填 subject_ref，重複的有效同意只留最新一筆。"""
    import hashlib
    import hmac

    from app.settings import LOCAL_DEV_CONSENT_SUBJECT_KEY

    cfg = _alembic_config(empty_database_url)
    command.upgrade(cfg, "0003")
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

    command.upgrade(cfg, "0004")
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

    # downgrade 回 0003：帳號已刪除的紀錄無法放回 NOT NULL 的 user_id，會被移除。
    command.downgrade(cfg, "0003")
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM consent_records")).scalar_one() == 0


def test_0005_backfills_auth_issuer(empty_database_url: str, engine: Engine) -> None:
    """0005 把既有使用者的 auth_issuer 回填成 Google，唯一鍵改成 (auth_issuer, auth_subject)。"""
    from sqlalchemy.exc import IntegrityError

    google = "https://accounts.google.com"
    cfg = _alembic_config(empty_database_url)
    command.upgrade(cfg, "0004")
    with engine.begin() as conn:
        conn.execute(text("INSERT INTO users (auth_subject) VALUES ('oidc|existing')"))
        conn.execute(text("INSERT INTO users (email) VALUES ('no-subject@example.invalid')"))

    command.upgrade(cfg, "0005")
    with engine.connect() as conn:
        rows = conn.execute(
            text("SELECT auth_issuer, auth_subject FROM users ORDER BY auth_subject NULLS LAST")
        ).all()
    assert [tuple(r) for r in rows] == [(google, "oidc|existing"), (None, None)]

    insert = text("INSERT INTO users (auth_issuer, auth_subject) VALUES (:i, :s)")
    # 同 issuer 同 sub：違反唯一鍵。
    with (
        pytest.raises(IntegrityError, match="users_auth_issuer_auth_subject_key"),
        engine.begin() as conn,
    ):
        conn.execute(insert, {"i": google, "s": "oidc|existing"})
    # 不同 issuer 同 sub：可以。
    with engine.begin() as conn:
        conn.execute(insert, {"i": "https://appleid.apple.com", "s": "oidc|existing"})
    # 只有 issuer 或只有 subject：違反 check。
    for issuer, subject in ((google, None), (None, "oidc|lonely")):
        with (
            pytest.raises(IntegrityError, match="users_auth_identity_check"),
            engine.begin() as conn,
        ):
            conn.execute(insert, {"i": issuer, "s": subject})

    # downgrade：先移除跨 issuer 的重複 sub，才能重建只有 sub 的唯一鍵。
    with engine.begin() as conn:
        conn.execute(text("DELETE FROM users WHERE auth_issuer = 'https://appleid.apple.com'"))
    command.downgrade(cfg, "0004")
    with engine.connect() as conn:
        columns = set(
            conn.execute(
                text("SELECT column_name FROM information_schema.columns WHERE table_name='users'")
            ).scalars()
        )
        assert "auth_issuer" not in columns
        uniques = set(
            conn.execute(text("SELECT conname FROM pg_constraint WHERE contype = 'u'")).scalars()
        )
        assert "users_auth_subject_key" in uniques
        assert "users_auth_issuer_auth_subject_key" not in uniques


def test_0006_refuses_non_empty_subscriptions(empty_database_url: str, engine: Engine) -> None:
    """0006 重建 subscriptions：舊表已有資料時中止，不默默丟資料。"""
    cfg = _alembic_config(empty_database_url)
    command.upgrade(cfg, "0005")
    with engine.begin() as conn:
        user_id = conn.execute(
            text(
                "INSERT INTO users (auth_issuer, auth_subject) "
                "VALUES ('https://accounts.google.com', 'oidc|sub') RETURNING id"
            )
        ).scalar_one()
        conn.execute(
            text(
                "INSERT INTO subscriptions (user_id, provider, plan_code, status) "
                "VALUES (:u, 'stripe', 'pro', 'active')"
            ),
            {"u": user_id},
        )

    with pytest.raises(RuntimeError, match="subscriptions 已有資料"):
        command.upgrade(cfg, "0006")
    with engine.connect() as conn:
        assert conn.execute(text("SELECT version_num FROM alembic_version")).scalar() == "0005"
        assert conn.execute(text("SELECT count(*) FROM subscriptions")).scalar() == 1


def test_0006_downgrade_refuses_non_empty_subscriptions(
    empty_database_url: str, engine: Engine
) -> None:
    cfg = _alembic_config(empty_database_url)
    command.upgrade(cfg, "0006")
    with engine.begin() as conn:
        user_id = conn.execute(
            text(
                "INSERT INTO users (auth_issuer, auth_subject) "
                "VALUES ('https://accounts.google.com', 'oidc|sub') RETURNING id"
            )
        ).scalar_one()
        conn.execute(
            text(
                "INSERT INTO subscriptions (user_id, platform, product_id, plan, "
                "original_transaction_id, status, environment, expires_at) "
                "VALUES (:u, 'apple', 'posego.yearly', 'yearly', '1000', 'active', "
                "'sandbox', now() + interval '1 day')"
            ),
            {"u": user_id},
        )
    with pytest.raises(RuntimeError, match="subscriptions 已有資料"):
        command.downgrade(cfg, "0005")
