"""姿勢圖鑑 API（/poses、/poses/{id}、/recommendations）與 seed／catalog 對齊的測試。

需要 PostgreSQL（見 conftest）：每個測試一個全新資料庫，migration 到 head 後執行 seed。
"""

import json
import uuid
from collections.abc import Iterator
from itertools import product
from pathlib import Path
from typing import Any

import pytest
from alembic import command
from alembic.config import Config
from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import Engine, create_engine, func, select, update
from sqlalchemy.orm import Session, sessionmaker

from app.db.models import Pose, PoseSceneMapping, Recommendation, Scene
from app.db.session import get_db_session
from app.seed import DEMO_POSES, SCENES, STYLES, run
from tests.conftest import TokenFactory, bearer

BACKEND_DIR = Path(__file__).resolve().parents[1]
CATALOG_PATH = BACKEND_DIR.parent / "assets" / "poses" / "catalog.json"

# catalog.json（App 本機 catalog 的唯一依據）的難度字串對應到 API 的字串。
DIFFICULTY_FROM_CATALOG = {"beginner": "beginner", "mid": "intermediate"}
GENDER_FROM_CATALOG = {"F": "female", "M": "male"}
# 只存在於 App 本機目錄、後端 seed 與 API 不收錄的場景：手勢（#103）。
APP_ONLY_SCENES = {"gesture"}


def _full_catalog() -> list[dict[str, Any]]:
    """App 本機 catalog 的全部姿勢（目前 320 式，數量不寫死）。"""
    return json.loads(CATALOG_PATH.read_text(encoding="utf-8"))["poses"]


def _catalog() -> list[dict[str, Any]]:
    """catalog 中被 seed 收錄的姿勢（順序同 seed）。

    seed 只放 `app/data/poses.json` 的少數示範式（不是整份 catalog），所以 API 回傳的內容
    要與 catalog 裡「同 slug」的項目比對。
    """
    by_slug = {c["slug"]: c for c in _full_catalog()}
    return [by_slug[p.slug] for p in DEMO_POSES if p.slug in by_slug]


# --- seed 與 catalog 對齊（不需要資料庫）---


def test_seed_poses_align_with_catalog_json() -> None:
    full = _full_catalog()
    assert len({c["slug"] for c in full}) == len(full), "catalog 的 slug 不可重複"
    catalog = _catalog()
    # seed 的每一式都必須存在於實際的 catalog（slug 對得上）。
    assert [p.slug for p in DEMO_POSES] == [c["slug"] for c in catalog]
    assert len(DEMO_POSES) > 0
    by_slug = {p.slug: p for p in DEMO_POSES}
    for entry in catalog:
        pose = by_slug[entry["slug"]]
        assert pose.name == entry["name"]
        assert pose.description == entry["pose"]
        assert list(pose.scenes) == [entry["scene"]]
        assert pose.gender == GENDER_FROM_CATALOG[entry["gender"]]
        assert pose.difficulty == DIFFICULTY_FROM_CATALOG[entry["difficulty"]]
        assert pose.framing == entry["framing"]
        assert pose.asset_key.endswith(f"/{entry['slug']}.jpg")
        assert pose.styles, "每式至少一個風格"
        assert {"head", "shoulders", "hands", "waist", "legs", "camera", "framing"} <= set(
            pose.body_instructions
        )
    assert {c["scene"] for c in catalog} == {s["slug"] for s in SCENES}
    assert {c["scene"] for c in full} <= {s["slug"] for s in SCENES} | APP_ONLY_SCENES
    assert {style for p in DEMO_POSES for style in p.styles} <= {s["slug"] for s in STYLES}


# --- API ---


@pytest.fixture
def db_engine(empty_database_url: str) -> Iterator[Engine]:
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.attributes["database_url"] = empty_database_url
    cfg.attributes["skip_logging_config"] = True
    command.upgrade(cfg, "head")
    engine = create_engine(empty_database_url)
    run(engine)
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


def _list(client: TestClient, **params: Any) -> dict[str, Any]:
    r = client.get("/api/v1/poses", params=params)
    assert r.status_code == 200, r.text
    body: dict[str, Any] = r.json()
    return body


def _slugs(body: dict[str, Any]) -> list[str]:
    return [item["slug"] for item in body["items"]]


def test_poses_are_public_and_list_matches_contract_shape(db_client: TestClient) -> None:
    body = _list(db_client, limit=100)  # 不帶 token
    assert body["total"] == len(DEMO_POSES)
    assert (body["limit"], body["offset"]) == (100, 0)
    assert _slugs(body) == sorted(p.slug for p in DEMO_POSES)
    item = next(i for i in body["items"] if i["slug"] == "beach-look-back")
    assert set(item) == {
        "id",
        "slug",
        "name",
        "description",
        "people_min",
        "people_max",
        "difficulty",
        "gender",
        "framing",
        "scene",
        "styles",
        "thumbnail_url",
    }
    assert item["name"] == "海邊回眸"
    assert (item["people_min"], item["people_max"]) == (1, 1)
    assert item["gender"] == "female"
    assert item["difficulty"] == "beginner"
    assert item["framing"] == "full"
    assert item["scene"] == "beach"
    assert item["styles"] == ["natural", "romantic"]
    assert item["thumbnail_url"] == "placeholder://poses/beach-look-back.jpg"


def test_default_pagination(db_client: TestClient) -> None:
    body = _list(db_client)
    assert (body["limit"], body["offset"], body["total"]) == (20, 0, len(DEMO_POSES))
    assert len(body["items"]) == 20


@pytest.mark.parametrize(
    ("params", "expected"),
    [
        ({"people_count": 1}, lambda e: True),
        ({"people_count": 2}, lambda e: False),
        ({"gender": "female"}, lambda e: e["gender"] == "F"),
        ({"gender": "male"}, lambda e: e["gender"] == "M"),
        ({"gender": "any"}, lambda e: False),
        ({"scene": "beach"}, lambda e: e["scene"] == "beach"),
        ({"scene": "city"}, lambda e: e["scene"] == "city"),
        ({"difficulty": "beginner"}, lambda e: e["difficulty"] == "beginner"),
        ({"difficulty": "intermediate"}, lambda e: e["difficulty"] == "mid"),
        ({"difficulty": "advanced"}, lambda e: False),
        (
            {"people_count": 1, "gender": "female", "scene": "cafe"},
            lambda e: e["gender"] == "F" and e["scene"] == "cafe",
        ),
        (
            {"gender": "male", "difficulty": "intermediate"},
            lambda e: e["gender"] == "M" and e["difficulty"] == "mid",
        ),
        (
            {"scene": "landmark", "gender": "female", "difficulty": "intermediate"},
            lambda e: e["scene"] == "landmark" and e["gender"] == "F" and e["difficulty"] == "mid",
        ),
        ({"scene": "nowhere"}, lambda e: False),
        ({"style": "nowhere"}, lambda e: False),
    ],
)
def test_filters_match_catalog(
    db_client: TestClient, params: dict[str, Any], expected: Any
) -> None:
    want = sorted(e["slug"] for e in _catalog() if expected(e))
    body = _list(db_client, limit=100, **params)
    assert _slugs(body) == want
    assert body["total"] == len(want)


def test_every_scene_gender_difficulty_combination_matches_catalog(db_client: TestClient) -> None:
    """全部 8 場景 x 3 性別 x 3 難度的篩選組合，結果都與 catalog.json 計算的一致。"""
    catalog = _catalog()
    for scene, gender, difficulty in product(
        [s["slug"] for s in SCENES],
        ["female", "male", "any"],
        ["beginner", "intermediate", "advanced"],
    ):
        want = sorted(
            e["slug"]
            for e in catalog
            if e["scene"] == scene
            and GENDER_FROM_CATALOG[e["gender"]] == gender
            and DIFFICULTY_FROM_CATALOG[e["difficulty"]] == difficulty
        )
        body = _list(db_client, scene=scene, gender=gender, difficulty=difficulty, limit=100)
        assert _slugs(body) == want, (scene, gender, difficulty)
        assert body["total"] == len(want)


@pytest.mark.parametrize("style", [s["slug"] for s in STYLES])
def test_style_filter(db_client: TestClient, style: str) -> None:
    want = sorted(p.slug for p in DEMO_POSES if style in p.styles)
    body = _list(db_client, style=style, limit=100)
    assert _slugs(body) == want
    assert all(style in item["styles"] for item in body["items"])


def test_style_combined_with_other_filters(db_client: TestClient) -> None:
    want = sorted(
        p.slug
        for p in DEMO_POSES
        if "romantic" in p.styles and "beach" in p.scenes and p.gender == "female"
    )
    assert want  # 測試資料至少要有一筆，組合才有意義
    body = _list(db_client, style="romantic", scene="beach", gender="female")
    assert _slugs(body) == want


def test_pagination_walks_all_pages_without_overlap(db_client: TestClient) -> None:
    everything = _slugs(_list(db_client, limit=100))
    collected: list[str] = []
    offset = 0
    while True:
        page = _list(db_client, limit=10, offset=offset)
        assert page["total"] == len(DEMO_POSES)
        collected += _slugs(page)
        if len(page["items"]) < 10:
            break
        offset += 10
    assert collected == everything
    assert len(set(collected)) == len(DEMO_POSES)


def test_pagination_with_filter_and_edges(db_client: TestClient) -> None:
    first = _list(db_client, gender="female", limit=5, offset=0)
    second = _list(db_client, gender="female", limit=5, offset=5)
    assert first["total"] == second["total"] == 16
    assert len(first["items"]) == len(second["items"]) == 5
    assert not set(_slugs(first)) & set(_slugs(second))
    last = _list(db_client, gender="female", limit=5, offset=15)
    assert len(last["items"]) == 1
    beyond = _list(db_client, gender="female", limit=5, offset=16)
    assert beyond["items"] == []
    assert beyond["total"] == 16


@pytest.mark.parametrize(
    "params",
    [
        {"limit": 0},
        {"limit": 101},
        {"offset": -1},
        {"people_count": 0},
        {"people_count": 51},
        {"gender": "robot"},
        {"difficulty": "mid"},  # API 用 intermediate；mid 只存在於 App 的本機 catalog
        {"scene": ""},
    ],
)
def test_invalid_query_returns_validation_envelope(
    db_client: TestClient, params: dict[str, Any]
) -> None:
    r = db_client.get("/api/v1/poses", params=params)
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "validation_error"


def test_non_published_poses_are_hidden(db_client: TestClient, db_engine: Engine) -> None:
    with Session(db_engine) as db:
        db.execute(update(Pose).where(Pose.slug == "beach-look-back").values(status="draft"))
        db.commit()
    body = _list(db_client, limit=100)
    assert body["total"] == 31
    assert "beach-look-back" not in _slugs(body)


def test_scene_is_highest_relevance_one(db_client: TestClient, db_engine: Engine) -> None:
    with Session(db_engine) as db:
        pose = db.scalars(select(Pose).where(Pose.slug == "beach-look-back")).one()
        landmark = db.scalars(select(Scene).where(Scene.slug == "landmark")).one()
        db.add(PoseSceneMapping(pose_id=pose.id, scene_id=landmark.id, relevance=2))
        db.commit()
    item = next(i for i in _list(db_client, limit=100)["items"] if i["slug"] == "beach-look-back")
    assert item["scene"] == "beach"
    # 次要場景也能篩到，但不會變成回應的主要場景。
    assert "beach-look-back" in _slugs(_list(db_client, scene="landmark", limit=100))


def test_get_pose_detail(db_client: TestClient) -> None:
    summary = next(i for i in _list(db_client, limit=100)["items"] if i["slug"] == "cafe-hair-tuck")
    r = db_client.get(f"/api/v1/poses/{summary['id']}")
    assert r.status_code == 200, r.text
    detail = r.json()
    for key, value in summary.items():
        assert detail[key] == value
    assert detail["tripod_friendly"] is True
    assert detail["camera_angle"] == "eye_level"
    assert {"head", "shoulders", "hands", "waist", "legs", "camera", "framing"} <= set(
        detail["body_instructions"]
    )
    assert detail["safety_notes"]
    assert detail["assets"] == [
        {"asset_type": "human_demo_image", "url": "placeholder://poses/cafe-hair-tuck.jpg"}
    ]


def test_get_pose_404_and_422(db_client: TestClient) -> None:
    missing = db_client.get(f"/api/v1/poses/{uuid.uuid4()}")
    assert missing.status_code == 404
    assert missing.json()["error"]["code"] == "not_found"
    bad = db_client.get("/api/v1/poses/not-a-uuid")
    assert bad.status_code == 422


def test_draft_pose_detail_is_404(db_client: TestClient, db_engine: Engine) -> None:
    with Session(db_engine) as db:
        pose = db.scalars(select(Pose).where(Pose.slug == "beach-look-back")).one()
        pose_id = pose.id
        pose.status = "draft"
        db.commit()
    assert db_client.get(f"/api/v1/poses/{pose_id}").status_code == 404


# --- /recommendations（需登入）---


def test_recommendations_require_authentication(db_client: TestClient) -> None:
    r = db_client.post("/api/v1/recommendations", json={"people_count": 1})
    assert r.status_code == 401


def test_recommendations_rank_by_scene_and_style(
    db_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    r = db_client.post(
        "/api/v1/recommendations",
        json={"people_count": 1, "scene": "beach", "style": "romantic", "limit": 3},
        headers=bearer(make_token("oidc|rec")),
    )
    assert r.status_code == 200, r.text
    body = r.json()
    assert len(body["items"]) == 3
    assert body["explanation"]
    # 海邊 4 式相關度與風格相同，排在前面的都是海邊且符合風格。
    assert all(i["scene"] == "beach" and "romantic" in i["styles"] for i in body["items"])
    with Session(db_engine) as db:
        row = db.scalars(select(Recommendation)).one()
        assert row.provider == "rule-based"
        assert row.recommended_pose_ids == [i["id"] for i in body["items"]]
        assert row.request_context["scene"] == "beach"
        assert row.user_id is not None


def test_recommendations_filters_and_limit(db_client: TestClient, make_token: TokenFactory) -> None:
    headers = bearer(make_token("oidc|rec2"))
    none = db_client.post("/api/v1/recommendations", json={"people_count": 2}, headers=headers)
    assert none.status_code == 200
    assert none.json()["items"] == []

    mid = db_client.post(
        "/api/v1/recommendations",
        json={"people_count": 1, "difficulty": "intermediate", "limit": 20},
        headers=headers,
    )
    assert len(mid.json()["items"]) == 8
    assert all(i["difficulty"] == "intermediate" for i in mid.json()["items"])

    default_limit = db_client.post(
        "/api/v1/recommendations", json={"people_count": 1}, headers=headers
    )
    assert len(default_limit.json()["items"]) == 5

    bad = db_client.post(
        "/api/v1/recommendations", json={"people_count": 0, "limit": 99}, headers=headers
    )
    assert bad.status_code == 422


def test_recommendation_history_is_per_user(
    db_client: TestClient, db_engine: Engine, make_token: TokenFactory
) -> None:
    for sub in ("oidc|a", "oidc|b"):
        r = db_client.post(
            "/api/v1/recommendations",
            json={"people_count": 1},
            headers=bearer(make_token(sub)),
        )
        assert r.status_code == 200
    with Session(db_engine) as db:
        owners = db.scalar(select(func.count(func.distinct(Recommendation.user_id))))
        assert owners == 2
