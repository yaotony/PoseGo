#!/usr/bin/env python3
"""檢查 assets/poses/catalog.json 的姿勢目錄（issue #52：320 式）。

檢查項目：
- 共 320 式；8 個場景 × 女（F）／男（M）每組恰好 20 式，且依場景、性別順序排列。
- slug（英文 kebab-case）與 name（繁中 4 到 6 字）全目錄唯一。
- 欄位齊全、值合法；asset 指向 assets/poses/<slug>.jpg。
- pose 描述 30 到 60 字（最早的 32 式描述較短，沿用既有示範照，不檢查字數）。
- 每組難度與構圖比例大致平衡（beginner 12 到 16、half 3 到 8）。

用法：
    python3 assets/poses/tool/validate_catalog.py [catalog.json 路徑]
有錯誤時列出全部錯誤並以 exit 1 結束。
"""

from __future__ import annotations

import json
import pathlib
import re
import sys
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parents[1]  # assets/poses/
DEFAULT = ROOT / "catalog.json"

FIELDS = {
    "scene",
    "gender",
    "slug",
    "name",
    "pose",
    "difficulty",
    "framing",
    "asset",
    "existing",
    "style",
    "camera_angle",
}
GENDERS = ["F", "M"]
DIFFICULTIES = {"beginner", "mid"}
FRAMINGS = {"full", "half"}
STYLES = {"natural", "romantic", "friends", "family", "playful", "editorial"}
CAMERA_ANGLES = {"eye_level", "low", "high"}
PER_GROUP = 20
SLUG_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)+$")
POSE_LEN = (30, 60)
NAME_LEN = (4, 6)
BEGINNER_RANGE = (12, 16)
HALF_RANGE = (3, 8)

# 最早的 32 式：示範照已依當時較短的描述產生，描述不改、不檢查字數。
LEGACY = {
    "beach-look-back", "beach-sit-knees", "beach-walk-away", "beach-squat-look",
    "mountain-arms-wide", "mountain-sit-rock", "mountain-point-far", "mountain-trail-walk",
    "street-walk-turn", "city-lean-pole", "wall-arms-up", "city-crosswalk-stride",
    "garden-smell-flower", "garden-twirl", "garden-bench-relax", "garden-path-hands-pocket",
    "cafe-hair-tuck", "cafe-cup-window", "cafe-chin-rest", "cafe-door-lean",
    "landmark-back-look", "landmark-jump", "landmark-arms-cross", "landmark-step-up",
    "indoor-window-light", "indoor-sofa-curl", "indoor-stair-sit", "indoor-doorframe",
    "other-umbrella", "other-bike-lean", "other-skateboard", "other-sunset-silhouette",
}  # fmt: skip

# 姿勢描述不可出現的字（未成年、裸露、危險動作）。
BANNED = [
    "兒童", "小孩", "孩童", "未成年", "學生制服", "比基尼", "裸", "泳裝", "內衣",
    "懸崖", "崖邊", "欄杆上", "爬上欄杆", "站在欄杆", "倒立", "後空翻", "車道中央",
]  # fmt: skip


def validate(data: dict) -> list[str]:
    errors: list[str] = []
    scenes = [s["slug"] for s in data.get("scenes", [])]
    if len(scenes) != 8:
        errors.append(f"scenes 應為 8 個，實際 {len(scenes)}")
    poses = data.get("poses", [])
    if len(poses) != len(scenes) * len(GENDERS) * PER_GROUP:
        errors.append(f"poses 應為 320 式，實際 {len(poses)}")

    slugs: Counter[str] = Counter()
    names: Counter[str] = Counter()
    groups: dict[tuple[str, str], list[dict]] = {}
    order: list[tuple[str, str]] = []
    for i, p in enumerate(poses):
        where = f"第 {i + 1} 式 {p.get('slug', '?')}"
        missing = FIELDS - p.keys()
        extra = p.keys() - FIELDS
        if missing:
            errors.append(f"{where} 缺欄位：{sorted(missing)}")
            continue
        if extra:
            errors.append(f"{where} 多出欄位：{sorted(extra)}")
        slug, name, pose = p["slug"], p["name"], p["pose"]
        slugs[slug] += 1
        names[name] += 1
        if p["scene"] not in scenes:
            errors.append(f"{where} scene 不合法：{p['scene']}")
        if p["gender"] not in GENDERS:
            errors.append(f"{where} gender 不合法：{p['gender']}")
        if p["difficulty"] not in DIFFICULTIES:
            errors.append(f"{where} difficulty 不合法：{p['difficulty']}")
        if p["framing"] not in FRAMINGS:
            errors.append(f"{where} framing 不合法：{p['framing']}")
        if p["style"] not in STYLES:
            errors.append(f"{where} style 不合法：{p['style']}")
        if p["camera_angle"] not in CAMERA_ANGLES:
            errors.append(f"{where} camera_angle 不合法：{p['camera_angle']}")
        if not isinstance(p["existing"], bool):
            errors.append(f"{where} existing 應為布林值")
        if not SLUG_RE.match(slug):
            errors.append(f"{where} slug 不是英文 kebab-case")
        if slug not in LEGACY and not slug.startswith(f"{p['scene']}-"):
            errors.append(f"{where} slug 應以場景前綴 {p['scene']}- 開頭")
        if p["asset"] != f"assets/poses/{slug}.jpg":
            errors.append(f"{where} asset 應為 assets/poses/{slug}.jpg")
        if not NAME_LEN[0] <= len(name) <= NAME_LEN[1]:
            errors.append(f"{where} name「{name}」{len(name)} 字，應為 4 到 6 字")
        if slug not in LEGACY:
            if not POSE_LEN[0] <= len(pose) <= POSE_LEN[1]:
                errors.append(
                    f"{where} pose {len(pose)} 字，應為 {POSE_LEN[0]} 到 {POSE_LEN[1]} 字"
                )
            if p["existing"]:
                errors.append(f"{where} 新姿勢的 existing 應為 false")
        for word in BANNED:
            if word in pose:
                errors.append(f"{where} pose 含不允許的字「{word}」")
        key = (p["scene"], p["gender"])
        if key not in groups:
            groups[key] = []
            order.append(key)
        groups[key].append(p)

    for slug, n in slugs.items():
        if n > 1:
            errors.append(f"slug 重複 {n} 次：{slug}")
    for name, n in names.items():
        if n > 1:
            errors.append(f"name 重複 {n} 次：{name}")

    expected_order = [(s, g) for s in scenes for g in GENDERS]
    if order != expected_order:
        errors.append("姿勢未依場景、性別（F 再 M）連續排列")
    for key in expected_order:
        group = groups.get(key, [])
        label = f"{key[0]}／{key[1]}"
        if len(group) != PER_GROUP:
            errors.append(f"{label} 應為 {PER_GROUP} 式，實際 {len(group)}")
            continue
        beginner = sum(p["difficulty"] == "beginner" for p in group)
        half = sum(p["framing"] == "half" for p in group)
        if not BEGINNER_RANGE[0] <= beginner <= BEGINNER_RANGE[1]:
            errors.append(f"{label} beginner {beginner} 式，應為 12 到 16 式")
        if not HALF_RANGE[0] <= half <= HALF_RANGE[1]:
            errors.append(f"{label} half {half} 式，應為 3 到 8 式")
        poses_in_group = Counter(p["pose"] for p in group)
        for text, n in poses_in_group.items():
            if n > 1:
                errors.append(f"{label} pose 描述重複：{text}")
    return errors


def summary(data: dict) -> str:
    poses = data["poses"]
    lines = [f"共 {len(poses)} 式（新 {sum(p['slug'] not in LEGACY for p in poses)} 式）"]
    for s in data["scenes"]:
        for g in GENDERS:
            group = [p for p in poses if p["scene"] == s["slug"] and p["gender"] == g]
            b = sum(p["difficulty"] == "beginner" for p in group)
            h = sum(p["framing"] == "half" for p in group)
            lines.append(
                f"  {s['slug']:<9}{g}  {len(group):>2} 式  "
                f"beginner:mid = {b}:{len(group) - b}  full:half = {len(group) - h}:{h}"
            )
    new = [len(p["pose"]) for p in poses if p["slug"] not in LEGACY]
    if new:
        lines.append(f"新姿勢描述字數 {min(new)} 到 {max(new)}，平均 {sum(new) / len(new):.1f}")
    return "\n".join(lines)


def main() -> int:
    path = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT
    data = json.loads(path.read_text(encoding="utf-8"))
    errors = validate(data)
    if errors:
        print(f"catalog 檢查失敗，共 {len(errors)} 項：")
        for e in errors:
            print(f"- {e}")
        return 1
    print("catalog 檢查通過")
    print(summary(data))
    return 0


if __name__ == "__main__":
    sys.exit(main())
