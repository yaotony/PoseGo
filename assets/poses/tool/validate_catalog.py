#!/usr/bin/env python3
"""檢查 assets/poses/catalog.json 的姿勢目錄（issue #52：320 式；#101：加多人 80 式；#103：加手勢 16 式，共 416 式）。

檢查項目：
- 共 416 式；8 個一般場景 × 女（F）20、男（M）20、2 人 6、3 人以上 4，且依場景、女、男、2 人、3 人以上排列；
  最後是 `gesture` 手勢場景 16 式（#103，不受 F20／M20／6／4 與難度構圖比例限制）。
- 手勢場景姿勢：`gender` 為 `any`、`people` 為 2 或 3、slug 以 `gesture-` 開頭、`tags` 為 `["gesture"]`；
  其他場景的姿勢不寫 `tags`。
- 多人姿勢 `gender` 為 `any`、`people` 為 2（slug 含 `-duo-`）或 3（3 人以上，slug 含 `-group-`）；
  1 人姿勢不寫 `people`（預設 1）。
- slug（英文 kebab-case）與 name（繁中 4 到 6 字）全目錄唯一。
- 欄位齊全、值合法；asset 指向 assets/poses/<slug>.jpg。
- pose 描述 30 到 60 字（多人姿勢 20 到 40 字；最早的 32 式描述較短，沿用既有示範照，不檢查字數）。
- 每組難度與構圖比例大致平衡（1 人每組 beginner 12 到 16、half 3 到 8；
  2 人 beginner 4 到 6、half 1 到 3；3 人以上 beginner 2 到 4、half 0 到 2）。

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
OPTIONAL_FIELDS = {"people", "tags"}  # people：1 人姿勢不寫，預設 1；tags：只有手勢場景（#103）
GENDERS = ["F", "M", "any"]
# 目錄裡的分組：女、男、2 人、3 人以上（依序排列）。
GROUPS = ["F", "M", "duo", "group"]
# 手勢場景（#103）：獨立一組，16 式，2 人與 3 人以上混排。
GESTURE_SCENE = "gesture"
GESTURE_COUNT = 16
PER_GROUP = {"F": 20, "M": 20, "duo": 6, "group": 4}
# 每組 (beginner 下限, 上限, half 下限, 上限)
RATIO = {
    "F": (12, 16, 3, 8),
    "M": (12, 16, 3, 8),
    "duo": (4, 6, 1, 3),
    "group": (2, 4, 0, 2),
}
DIFFICULTIES = {"beginner", "mid"}
FRAMINGS = {"full", "half"}
STYLES = {"natural", "romantic", "friends", "family", "playful", "editorial"}
CAMERA_ANGLES = {"eye_level", "low", "high"}
SLUG_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)+$")
POSE_LEN = (30, 60)
POSE_LEN_MULTI = (20, 40)  # 多人姿勢描述 20 到 40 字（#101）
NAME_LEN = (4, 6)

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
    if len(scenes) != 9 or scenes[-1] != GESTURE_SCENE:
        errors.append(f"scenes 應為 8 個一般場景加最後的 gesture，實際 {scenes}")
    regular = [s for s in scenes if s != GESTURE_SCENE]
    poses = data.get("poses", [])
    total = len(regular) * sum(PER_GROUP.values()) + GESTURE_COUNT
    if len(poses) != total:
        errors.append(f"poses 應為 {total} 式，實際 {len(poses)}")

    slugs: Counter[str] = Counter()
    names: Counter[str] = Counter()
    groups: dict[tuple[str, str], list[dict]] = {}
    order: list[tuple[str, str]] = []
    prev: tuple[str, str] | None = None
    for i, p in enumerate(poses):
        where = f"第 {i + 1} 式 {p.get('slug', '?')}"
        missing = FIELDS - p.keys()
        extra = p.keys() - FIELDS - OPTIONAL_FIELDS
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
        is_gesture = p["scene"] == GESTURE_SCENE
        if is_gesture != ("tags" in p) or (is_gesture and p["tags"] != ["gesture"]):
            errors.append(f"{where} 只有手勢場景的姿勢要有 tags，且應為 ['gesture']")
        if p["asset"] != f"assets/poses/{slug}.jpg":
            errors.append(f"{where} asset 應為 assets/poses/{slug}.jpg")
        if not NAME_LEN[0] <= len(name) <= NAME_LEN[1]:
            errors.append(f"{where} name「{name}」{len(name)} 字，應為 4 到 6 字")
        if slug not in LEGACY:
            lo, hi = POSE_LEN_MULTI if p["gender"] == "any" else POSE_LEN
            if not lo <= len(pose) <= hi:
                errors.append(f"{where} pose {len(pose)} 字，應為 {lo} 到 {hi} 字")
            if p["existing"]:
                errors.append(f"{where} 新姿勢的 existing 應為 false")
        for word in BANNED:
            if word in pose:
                errors.append(f"{where} pose 含不允許的字「{word}」")
        people = p.get("people", 1)
        if p["gender"] == "any":
            if people not in (2, 3):
                errors.append(f"{where} 多人姿勢的 people 應為 2 或 3，實際 {people}")
            if is_gesture:
                kind = GESTURE_SCENE
            else:
                kind = "duo" if people == 2 else "group"
                if f"-{kind}-" not in slug:
                    errors.append(f"{where} slug 應含 -{kind}-")
        else:
            if people != 1:
                errors.append(f"{where} 1 人姿勢的 people 應為 1（或不寫），實際 {people}")
            kind = p["gender"]
        key = (p["scene"], kind)
        if key != prev:
            if key in groups:
                errors.append(f"{where} 分組 {key} 不連續")
            else:
                order.append(key)
            prev = key
        groups.setdefault(key, []).append(p)

    for slug, n in slugs.items():
        if n > 1:
            errors.append(f"slug 重複 {n} 次：{slug}")
    for name, n in names.items():
        if n > 1:
            errors.append(f"name 重複 {n} 次：{name}")

    expected_order = [(s, g) for s in regular for g in GROUPS] + [(GESTURE_SCENE, GESTURE_SCENE)]
    if order != expected_order:
        errors.append("姿勢未依場景、分組（女、男、2 人、3 人以上）連續排列")
    for key in expected_order:
        group = groups.get(key, [])
        label = f"{key[0]}／{key[1]}"
        is_gesture = key[0] == GESTURE_SCENE
        want = GESTURE_COUNT if is_gesture else PER_GROUP[key[1]]
        if len(group) != want:
            errors.append(f"{label} 應為 {want} 式，實際 {len(group)}")
            continue
        if not is_gesture:
            beginner = sum(p["difficulty"] == "beginner" for p in group)
            half = sum(p["framing"] == "half" for p in group)
            b_lo, b_hi, h_lo, h_hi = RATIO[key[1]]
            if not b_lo <= beginner <= b_hi:
                errors.append(f"{label} beginner {beginner} 式，應為 {b_lo} 到 {b_hi} 式")
            if not h_lo <= half <= h_hi:
                errors.append(f"{label} half {half} 式，應為 {h_lo} 到 {h_hi} 式")
        poses_in_group = Counter(p["pose"] for p in group)
        for text, n in poses_in_group.items():
            if n > 1:
                errors.append(f"{label} pose 描述重複：{text}")
    return errors


def group_of(p: dict) -> str:
    if p["gender"] != "any":
        return p["gender"]
    if p["scene"] == GESTURE_SCENE:
        return GESTURE_SCENE
    return "duo" if p.get("people", 1) == 2 else "group"


def summary(data: dict) -> str:
    poses = data["poses"]
    lines = [f"共 {len(poses)} 式（新 {sum(p['slug'] not in LEGACY for p in poses)} 式）"]
    for s in data["scenes"]:
        for g in [GESTURE_SCENE] if s["slug"] == GESTURE_SCENE else GROUPS:
            group = [p for p in poses if p["scene"] == s["slug"] and group_of(p) == g]
            b = sum(p["difficulty"] == "beginner" for p in group)
            h = sum(p["framing"] == "half" for p in group)
            lines.append(
                f"  {s['slug']:<9}{g:<6}{len(group):>2} 式  "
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
