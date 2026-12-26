"""/favorites 與 /sessions 的 API 測試：行為、授權、IDOR（需要 PostgreSQL，見 conftest）。"""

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
from sqlalchemy import Engine, create_engine, func, select
from sqlalchemy.orm import Session, sessionmaker

from app.db.models import CaptureSession, Favorite
from app.db.session import get_db_session
from tests.conftest import TokenFactory, bearer

BACKEND_DIR = Path(__file__).resolve().parents[1]
FAV = "/api/v1/favorites"
SES = "/api/v1/sessions"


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


def session_body(**overrides: Any) -> dict[str, Any]:
    started = datetime.now(UTC) - timedelta(minutes=10)
    body: dict[str, Any] = {
        "client_session_id": str(uuid.uuid4()),
        "pose_slug": "beach-look-back",
        "scene_slug": "beach",
        "people_count": 1,
        "capture_mode": "tripod",
        "started_at": started.isoformat(),
        "ended_at": (started + timedelta(minutes=5)).isoformat(),
        "photo_count": 4,
        "used_countdown": True,
    }
    body.update(overrides)
    return body


# --- 沒有 token ---


@pytest.mark.parametrize(
    ("method", "path"),
    [
        ("GET", FAV),
        ("POST", FAV),
        ("DELETE", f"{FAV}/beach-look-back"),
        ("GET", SES),
        ("POST", SES),
    ],
)
def test_requires_authentication(api: TestClient, method: str, path: str) -> None:
    r = api.request(method, path)
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "unauthorized"


# --- favorites ---


def test_favorites_add_list_remove(api: TestClient, alice: dict[str, str]) -> None:
    assert api.get(FAV, headers=alice).json() == {"items": []}

    first = api.post(FAV, json={"pose_slug": "beach-look-back"}, headers=alice)
    assert first.status_code == 201
    assert first.json()["pose_slug"] == "beach-look-back"
    api.post(FAV, json={"pose_slug": "cafe-hair-tuck"}, headers=alice)

    items = api.get(FAV, headers=alice).json()["items"]
    assert [i["pose_slug"] for i in items] == ["cafe-hair-tuck", "beach-look-back"]  # 新的在前
    assert items[1]["created_at"] == first.json()["created_at"]

    assert api.delete(f"{FAV}/beach-look-back", headers=alice).status_code == 204
    assert [i["pose_slug"] for i in api.get(FAV, headers=alice).json()["items"]] == [
        "cafe-hair-tuck"
    ]


def test_favorite_duplicate_is_409(api: TestClient, alice: dict[str, str]) -> None:
    assert api.post(FAV, json={"pose_slug": "p1"}, headers=alice).status_code == 201
    r = api.post(FAV, json={"pose_slug": "p1"}, headers=alice)
    assert r.status_code == 409
    assert r.json()["error"]["code"] == "conflict"


def test_remove_missing_favorite_is_404(api: TestClient, alice: dict[str, str]) -> None:
    r = api.delete(f"{FAV}/never-added", headers=alice)
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "not_found"


@pytest.mark.parametrize("slug", ["", "Has Space", "UPPER", "../etc", "x" * 121, "-lead"])
def test_favorite_rejects_bad_slug(api: TestClient, alice: dict[str, str], slug: str) -> None:
    assert api.post(FAV, json={"pose_slug": slug}, headers=alice).status_code == 422


def test_favorite_rejects_unknown_fields(api: TestClient, alice: dict[str, str]) -> None:
    r = api.post(FAV, json={"pose_slug": "p1", "user_id": str(uuid.uuid4())}, headers=alice)
    assert r.status_code == 422


def test_favorite_limit(api: TestClient, db_engine: Engine, alice: dict[str, str]) -> None:
    assert api.post(FAV, json={"pose_slug": "seed"}, headers=alice).status_code == 201
    with Session(db_engine) as db:
        user_id = db.scalars(select(Favorite.user_id)).one()
        db.add_all(Favorite(user_id=user_id, pose_slug=f"bulk-{i}") for i in range(499))
        db.commit()
    r = api.post(FAV, json={"pose_slug": "one-too-many"}, headers=alice)
    assert r.status_code == 422


def test_favorites_are_isolated_between_users(
    api: TestClient, alice: dict[str, str], mallory: dict[str, str]
) -> None:
    api.post(FAV, json={"pose_slug": "alice-only"}, headers=alice)

    # mallory 看不到 alice 的收藏。
    assert api.get(FAV, headers=mallory).json() == {"items": []}
    # mallory 刪 alice 的收藏：與不存在同樣回 404，且 alice 的收藏還在。
    r = api.delete(f"{FAV}/alice-only", headers=mallory)
    missing = api.delete(f"{FAV}/does-not-exist", headers=mallory)
    assert r.status_code == 404
    assert r.json()["error"]["message"] == missing.json()["error"]["message"]
    assert [i["pose_slug"] for i in api.get(FAV, headers=alice).json()["items"]] == ["alice-only"]
    # 同一個 slug 兩個人各自收藏互不影響。
    assert api.post(FAV, json={"pose_slug": "alice-only"}, headers=mallory).status_code == 201
    assert api.delete(f"{FAV}/alice-only", headers=mallory).status_code == 204
    assert len(api.get(FAV, headers=alice).json()["items"]) == 1


def test_favorite_links_server_pose_when_slug_matches(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    from app.seed import run

    run(db_engine)
    api.post(FAV, json={"pose_slug": "beach-look-back"}, headers=alice)
    api.post(FAV, json={"pose_slug": "only-in-app"}, headers=alice)
    with Session(db_engine) as db:
        linked = {f.pose_slug: f.pose_id is not None for f in db.scalars(select(Favorite))}
    assert linked == {"beach-look-back": True, "only-in-app": False}


# --- sessions ---


def test_create_and_list_session(api: TestClient, alice: dict[str, str]) -> None:
    body = session_body()
    r = api.post(SES, json=body, headers=alice)
    assert r.status_code == 201
    created = r.json()
    assert created["client_session_id"] == body["client_session_id"]
    assert created["pose_slug"] == "beach-look-back"
    assert created["scene_slug"] == "beach"
    assert created["photo_count"] == 4
    assert created["used_countdown"] is True
    assert created["capture_mode"] == "tripod"
    # 回應不含任何使用者識別或影像相關欄位。
    assert set(created) == {
        "id",
        "client_session_id",
        "pose_slug",
        "scene_slug",
        "people_count",
        "capture_mode",
        "started_at",
        "ended_at",
        "photo_count",
        "used_countdown",
    }

    listed = api.get(SES, headers=alice).json()
    assert listed["next_cursor"] is None
    assert [i["id"] for i in listed["items"]] == [created["id"]]


def test_session_replay_is_idempotent(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    body = session_body()
    first = api.post(SES, json=body, headers=alice)
    again = api.post(SES, json=body, headers=alice)
    assert first.status_code == 201
    assert again.status_code == 200
    assert again.json()["id"] == first.json()["id"]
    with Session(db_engine) as db:
        assert db.scalar(select(func.count()).select_from(CaptureSession)) == 1


def test_same_client_session_id_from_other_user_is_separate(
    api: TestClient, db_engine: Engine, alice: dict[str, str], mallory: dict[str, str]
) -> None:
    body = session_body()
    a = api.post(SES, json=body, headers=alice)
    m = api.post(SES, json=body, headers=mallory)
    assert a.status_code == 201
    assert m.status_code == 201  # 不會因為別人用過同一個 id 而被擋，也不會拿到別人的紀錄
    assert a.json()["id"] != m.json()["id"]


def test_sessions_are_isolated_between_users(
    api: TestClient, alice: dict[str, str], mallory: dict[str, str]
) -> None:
    a = api.post(SES, json=session_body(pose_slug="alice-pose"), headers=alice).json()
    api.post(SES, json=session_body(pose_slug="mallory-pose"), headers=mallory)

    alice_items = api.get(SES, headers=alice).json()["items"]
    mallory_items = api.get(SES, headers=mallory).json()["items"]
    assert [i["pose_slug"] for i in alice_items] == ["alice-pose"]
    assert [i["pose_slug"] for i in mallory_items] == ["mallory-pose"]
    assert a["id"] not in {i["id"] for i in mallory_items}


def test_list_sessions_orders_and_paginates(api: TestClient, alice: dict[str, str]) -> None:
    base = datetime.now(UTC) - timedelta(days=1)
    ids = []
    for i in range(5):
        started = base + timedelta(minutes=i)
        body = session_body(started_at=started.isoformat(), ended_at=None, photo_count=i)
        ids.append(api.post(SES, json=body, headers=alice).json()["id"])

    page1 = api.get(SES, params={"limit": 2}, headers=alice).json()
    assert [i["id"] for i in page1["items"]] == [ids[4], ids[3]]  # 新的在前
    assert page1["next_cursor"]
    page2 = api.get(SES, params={"limit": 2, "cursor": page1["next_cursor"]}, headers=alice).json()
    assert [i["id"] for i in page2["items"]] == [ids[2], ids[1]]
    page3 = api.get(SES, params={"limit": 2, "cursor": page2["next_cursor"]}, headers=alice).json()
    assert [i["id"] for i in page3["items"]] == [ids[0]]
    assert page3["next_cursor"] is None


def test_other_users_cursor_cannot_leak_rows(
    api: TestClient, alice: dict[str, str], mallory: dict[str, str]
) -> None:
    for _ in range(2):
        api.post(SES, json=session_body(), headers=alice)
    cursor = api.get(SES, params={"limit": 1}, headers=alice).json()["next_cursor"]
    assert cursor
    # mallory 拿 alice 的 cursor 也只會看到自己的（沒有任何 session，所以是空的）。
    r = api.get(SES, params={"cursor": cursor}, headers=mallory)
    assert r.status_code == 200
    assert r.json() == {"items": [], "next_cursor": None}


@pytest.mark.parametrize("limit", [0, 101, -1])
def test_list_sessions_limit_bounds(api: TestClient, alice: dict[str, str], limit: int) -> None:
    assert api.get(SES, params={"limit": limit}, headers=alice).status_code == 422


def test_list_sessions_bad_cursor(api: TestClient, alice: dict[str, str]) -> None:
    assert api.get(SES, params={"cursor": "###"}, headers=alice).status_code == 422
    assert api.get(SES, params={"cursor": "bm90LWEtY3Vyc29y"}, headers=alice).status_code == 422


def test_session_rejects_photo_and_keypoint_fields(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    for extra in (
        {"photo": "aGVsbG8="},
        {"photos": ["aGVsbG8="]},
        {"keypoints": [[0.1, 0.2]]},
        {"image_url": "https://example.invalid/a.jpg"},
        {"user_id": str(uuid.uuid4())},
    ):
        r = api.post(SES, json=session_body(**extra), headers=alice)
        assert r.status_code == 422, extra
    with Session(db_engine) as db:
        assert db.scalar(select(func.count()).select_from(CaptureSession)) == 0


def test_session_model_has_no_image_columns() -> None:
    columns = set(CaptureSession.__table__.columns.keys())
    assert not {c for c in columns if any(w in c for w in ("photo_data", "image", "keypoint"))}


@pytest.mark.parametrize(
    "overrides",
    [
        {"photo_count": -1},
        {"photo_count": 1001},
        {"people_count": 0},
        {"capture_mode": "assisted"},
        {"pose_slug": "Bad Slug"},
        {"scene_slug": ""},
        {"client_session_id": "not-a-uuid"},
        {"started_at": "2026-12-25T10:00:00"},  # 沒有時區
        {"used_countdown": "maybe"},
        {"ended_at": "2000-01-01T00:00:00+00:00"},  # 早於 started_at
        {"started_at": (datetime.now(UTC) + timedelta(days=30)).isoformat(), "ended_at": None},
    ],
)
def test_create_session_validation(
    api: TestClient, alice: dict[str, str], overrides: dict[str, Any]
) -> None:
    r = api.post(SES, json=session_body(**overrides), headers=alice)
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "validation_error"


def test_create_session_missing_required_fields(api: TestClient, alice: dict[str, str]) -> None:
    for field in ("client_session_id", "pose_slug", "scene_slug", "started_at", "photo_count"):
        body = session_body()
        del body[field]
        assert api.post(SES, json=body, headers=alice).status_code == 422, field
