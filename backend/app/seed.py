"""參考資料與示範姿勢的 seed。

用法（在 backend/ 目錄，需先 `alembic upgrade head`）：

    uv run python -m app.seed

以 slug upsert（INSERT ... ON CONFLICT DO UPDATE），執行幾次結果都一樣。
內容全部是合成資料：不含真實使用者、照片或個資，資產 URL 為 ``placeholder://`` 佔位。
"""

import argparse
import sys
import uuid
from collections.abc import Sequence
from dataclasses import asdict, dataclass
from typing import Any

from sqlalchemy import Engine, func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.db.models import (
    Base,
    Pose,
    PoseAsset,
    PoseCategory,
    PoseSceneMapping,
    PoseStyleMapping,
    Scene,
    Style,
)

PLACEHOLDER_SCHEME = "placeholder://"
SYNTHETIC_LICENSE = (
    "synthetic-placeholder：合成佔位圖，非真實人物；正式上線前須替換為原創或授權素材"
)

POSE_CATEGORIES: tuple[dict[str, Any], ...] = (
    {"slug": "solo", "name": "一人姿勢", "sort_order": 1},
    {"slug": "duo", "name": "雙人姿勢", "sort_order": 2},
    {"slug": "group", "name": "多人姿勢", "sort_order": 3},
    {"slug": "funny", "name": "趣味創意", "sort_order": 4},
)

SCENES: tuple[dict[str, Any], ...] = (
    {"slug": "beach", "name": "海邊"},
    {"slug": "mountain", "name": "山"},
    {"slug": "city-street", "name": "城市"},
    {"slug": "garden", "name": "花園"},
    {"slug": "cafe", "name": "咖啡廳"},
    {"slug": "landmark", "name": "地標"},
    {"slug": "indoor", "name": "室內"},
    {"slug": "other", "name": "其他"},
)

STYLES: tuple[dict[str, Any], ...] = (
    {"slug": "natural", "name": "自然"},
    {"slug": "romantic", "name": "浪漫"},
    {"slug": "friends", "name": "朋友"},
    {"slug": "family", "name": "家庭"},
    {"slug": "playful", "name": "俏皮"},
    {"slug": "editorial", "name": "時尚"},
)


@dataclass(frozen=True)
class DemoPose:
    slug: str
    name: str
    description: str
    category: str
    difficulty: str
    camera_angle: str
    body_instructions: dict[str, str]
    scenes: dict[str, int]  # scene slug -> relevance（1–5）
    styles: tuple[str, ...]
    safety_notes: str | None = None
    people_min: int = 1
    people_max: int = 1

    @property
    def asset_key(self) -> str:
        return f"{PLACEHOLDER_SCHEME}poses/{self.slug}.png"


DEMO_POSES: tuple[DemoPose, ...] = (
    DemoPose(
        slug="beach-look-back",
        name="海邊回眸",
        description="背對鏡頭走向海面，回頭看向鏡頭，帶出自然的回眸瞬間。",
        category="solo",
        difficulty="beginner",
        camera_angle="eye_level",
        body_instructions={
            "stance": "背對鏡頭，重心放在前腳，後腳腳跟微微抬起",
            "torso": "上半身向鏡頭方向轉約 45 度",
            "head": "下巴微收，回頭看向鏡頭",
            "hands": "雙手自然垂放，或一手輕扶帽緣",
        },
        scenes={"beach": 5, "landmark": 2},
        styles=("natural", "romantic"),
        safety_notes="浪大時與海水保持距離，腳架放在不會被浪打到的位置。",
    ),
    DemoPose(
        slug="wall-arms-up",
        name="靠牆張手",
        description="背靠有色彩或質感的牆面，雙手向上張開，營造輕鬆俏皮的感覺。",
        category="solo",
        difficulty="beginner",
        camera_angle="eye_level",
        body_instructions={
            "stance": "背部輕靠牆面，雙腳與肩同寬，一腳微彎",
            "torso": "身體正對鏡頭，肩膀放鬆",
            "head": "臉微微抬起，看向鏡頭或斜上方",
            "hands": "雙手向上張開成 V 字，手指自然伸展",
        },
        scenes={"city-street": 4, "indoor": 3, "landmark": 3},
        styles=("playful", "editorial"),
    ),
    DemoPose(
        slug="street-walk-turn",
        name="街頭回頭走",
        description="沿著街道往前走，走到一半回頭看鏡頭，呈現動態感的街拍。",
        category="solo",
        difficulty="intermediate",
        camera_angle="eye_level",
        body_instructions={
            "stance": "邁步往前走，抓拍腳步交錯的瞬間",
            "torso": "上半身微微側轉向鏡頭",
            "head": "回頭看向鏡頭，表情放鬆",
            "hands": "一手自然擺動，一手可拿包包或插口袋",
        },
        scenes={"city-street": 5, "landmark": 3},
        styles=("natural", "editorial"),
        safety_notes="只在人行道或行人區拍攝，注意來車與其他行人。",
    ),
    DemoPose(
        slug="cafe-hair-tuck",
        name="撥髮側站",
        description="側身站立，一手將頭髮撥到耳後，視線看向側前方，柔和自然。",
        category="solo",
        difficulty="beginner",
        camera_angle="eye_level",
        body_instructions={
            "stance": "身體側對鏡頭約 60 度，重心放在後腳",
            "torso": "肩膀放鬆，靠近鏡頭的肩膀微微下沉",
            "head": "臉朝側前方，視線看向遠處或略低",
            "hands": "靠近鏡頭的手將頭髮撥到耳後，另一手自然垂放",
        },
        scenes={"cafe": 5, "garden": 3, "indoor": 3},
        styles=("natural", "romantic"),
    ),
)


@dataclass(frozen=True)
class SeedCounts:
    pose_categories: int
    scenes: int
    styles: int
    poses: int
    pose_assets: int
    pose_scene_mapping: int
    pose_style_mapping: int


def _upsert_by_slug(
    session: Session,
    model: type[PoseCategory] | type[Scene] | type[Style] | type[Pose],
    rows: Sequence[dict[str, Any]],
    *,
    touch_updated_at: bool = False,
) -> dict[str, uuid.UUID]:
    """以 slug upsert（INSERT ... ON CONFLICT (slug) DO UPDATE），回傳 slug -> id。"""
    stmt = insert(model).values(list(rows))
    update_cols: dict[str, Any] = {k: stmt.excluded[k] for k in rows[0] if k != "slug"}
    if touch_updated_at:
        update_cols["updated_at"] = func.now()
    upsert = stmt.on_conflict_do_update(index_elements=["slug"], set_=update_cols).returning(
        model.slug, model.id
    )
    return {slug: id_ for slug, id_ in session.execute(upsert).all()}


def _upsert_poses(session: Session, category_ids: dict[str, uuid.UUID]) -> dict[str, uuid.UUID]:
    rows = [
        {
            "slug": p.slug,
            "name": p.name,
            "description": p.description,
            "category_id": category_ids[p.category],
            "people_min": p.people_min,
            "people_max": p.people_max,
            "difficulty": p.difficulty,
            "camera_angle": p.camera_angle,
            "tripod_friendly": True,
            "body_instructions": p.body_instructions,
            "safety_notes": p.safety_notes,
            "status": "published",
        }
        for p in DEMO_POSES
    ]
    return _upsert_by_slug(session, Pose, rows, touch_updated_at=True)


def _upsert_asset(session: Session, pose: DemoPose, pose_id: uuid.UUID) -> None:
    """pose_assets 沒有自然唯一鍵，以 (pose_id, storage_key) 找既有列，有就更新、沒有才新增。"""
    values = {
        "asset_type": "human_demo_image",
        "alt_text": f"{pose.name}示範圖（合成佔位）",
        "license_source": SYNTHETIC_LICENSE,
        "sort_order": 0,
    }
    existing = session.scalars(
        select(PoseAsset).where(
            PoseAsset.pose_id == pose_id, PoseAsset.storage_key == pose.asset_key
        )
    ).first()
    if existing is None:
        session.add(PoseAsset(pose_id=pose_id, storage_key=pose.asset_key, **values))
    else:
        for key, value in values.items():
            setattr(existing, key, value)


def seed(session: Session) -> None:
    """寫入參考資料與示範姿勢；不 commit，由呼叫端決定交易邊界。"""
    category_ids = _upsert_by_slug(session, PoseCategory, POSE_CATEGORIES)
    scene_ids = _upsert_by_slug(session, Scene, SCENES)
    style_ids = _upsert_by_slug(session, Style, STYLES)
    pose_ids = _upsert_poses(session, category_ids)

    scene_rows = [
        {"pose_id": pose_ids[p.slug], "scene_id": scene_ids[s], "relevance": r}
        for p in DEMO_POSES
        for s, r in p.scenes.items()
    ]
    scene_stmt = insert(PoseSceneMapping).values(scene_rows)
    session.execute(
        scene_stmt.on_conflict_do_update(
            index_elements=["pose_id", "scene_id"],
            set_={"relevance": scene_stmt.excluded.relevance},
        )
    )

    style_rows = [
        {"pose_id": pose_ids[p.slug], "style_id": style_ids[s]}
        for p in DEMO_POSES
        for s in p.styles
    ]
    session.execute(insert(PoseStyleMapping).values(style_rows).on_conflict_do_nothing())

    for pose in DEMO_POSES:
        _upsert_asset(session, pose, pose_ids[pose.slug])
    session.flush()


def count_rows(session: Session) -> SeedCounts:
    def n(model: type[Base]) -> int:
        return int(session.scalar(select(func.count()).select_from(model)) or 0)

    return SeedCounts(
        pose_categories=n(PoseCategory),
        scenes=n(Scene),
        styles=n(Style),
        poses=n(Pose),
        pose_assets=n(PoseAsset),
        pose_scene_mapping=n(PoseSceneMapping),
        pose_style_mapping=n(PoseStyleMapping),
    )


def run(engine: Engine) -> SeedCounts:
    """在單一交易內執行 seed，回傳執行後各表筆數。"""
    with Session(engine) as session, session.begin():
        seed(session)
    with Session(engine) as session:
        return count_rows(session)


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="python -m app.seed",
        description="寫入姿拍 PoseGo 的參考資料與示範姿勢（以 slug upsert，可重複執行）。",
    )
    parser.add_argument(
        "--allow-production",
        action="store_true",
        help="APP_ENV=production 時預設拒絕執行；確定要寫入時才加上此旗標。",
    )
    args = parser.parse_args(argv)

    from app.db.session import create_db_engine
    from app.settings import get_settings

    settings = get_settings()
    if settings.app_env == "production" and not args.allow_production:
        print("APP_ENV=production：未加 --allow-production，不執行 seed。", file=sys.stderr)
        return 2

    engine = create_db_engine(settings.database_url)
    try:
        counts = run(engine)
    finally:
        engine.dispose()
    for name, value in asdict(counts).items():
        print(f"{name}: {value}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
