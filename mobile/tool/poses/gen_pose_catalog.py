#!/usr/bin/env python3
"""由 repo 根目錄的 `assets/poses/catalog.json` 產生 `lib/shared/poses/pose_catalog.dart`。

catalog.json 是姿勢清單的唯一依據；改完 catalog 後執行本腳本，再跑
`fvm dart format lib/shared/poses/pose_catalog.dart` 與 `fvm flutter test test/pose_catalog_test.dart`。

貼紙填色（tone）不在 catalog.json 裡，由本腳本決定：
- 已出現在現有 pose_catalog.dart 的 slug 沿用原本的填色（重跑不會改色）。
- 多人姿勢（`gender: any`，`people` 2 或 3）各自成組（場景 × 人數），不與 1 人姿勢混排
  （手勢場景 `gesture` 的 2 人、3 人以上姿勢也依此各自成組）；
  `people` 欄位只在非 1 人時輸出（Pose 的預設值是 1）；`tags` 只在有值時輸出（#103）。
- 新 slug 依同組（場景 × 性別）的循環補上：每組前 2 式的填色加上同場景另一性別
  前 2 式沒用到的顏色，組成 4 色循環，所以同組任意連續 4 式填色都不同，
  首頁「女 2 式＋男 2 式」的預覽也是 4 種顏色（不用紅、白）。

用法：
    python3 mobile/tool/poses/gen_pose_catalog.py
"""

from __future__ import annotations

import json
import pathlib
import re

MOBILE = pathlib.Path(__file__).resolve().parents[2]
REPO = MOBILE.parent
CATALOG = REPO / "assets" / "poses" / "catalog.json"
OUT = MOBILE / "lib" / "shared" / "poses" / "pose_catalog.dart"
TONES = ["yellow", "mint", "grape", "coral"]
GENDER = {"F": "female", "M": "male", "any": "any"}
STYLE = {
    "natural": "natural",
    "romantic": "romantic",
    "friends": "friends",
    "family": "family",
    "playful": "playful",
    "editorial": "editorial",
}
CAMERA_ANGLE = {"eye_level": "eyeLevel", "low": "lowAngle", "high": "highAngle"}

HEADER = """import '../../app/theme/posego_palette.dart';
import 'pose.dart';

/// {count} 個開發期姿勢（8 場景 × 女 20、男 20、2 人 6、3 人以上 4，加手勢場景 16 式）。
///
/// **本檔由 `tool/poses/gen_pose_catalog.py` 從 repo 根目錄的
/// `assets/poses/catalog.json` 產生，不要手改**；改 catalog.json 後重跑腳本。
/// `test/pose_catalog_test.dart` 會比對 slug、場景、性別、難度、構圖、風格、相機角度與示範照路徑。
/// 選擇 Dart 常數而不是啟動時讀 JSON：資料是同步可用的，畫面與測試不用處理載入中狀態；
/// 後端姿勢 API 接上後改由 API 提供。
///
/// 貼紙填色只用黃／薄荷／葡萄紫／珊瑚（不用紅）：同組（場景 × 性別）任意連續 4 式各不相同，
/// 每個場景女、男各前 2 式（首頁預覽）也是 4 種不同顏色。
abstract final class PoseCatalog {{
  /// 拍攝畫面未指定姿勢時的預設姿勢，也是相機預覽 placeholder 的示範照。
  static const defaultPoseId = 'beach-look-back';

  static const all = <Pose>[
"""

FOOTER = """  ];

  static final Map<String, Pose> _bySlug = {for (final p in all) p.slug: p};

  /// 依 slug 找姿勢；找不到時回傳 null。
  static Pose? byId(String? id) => id == null ? null : _bySlug[id];

  /// 預設姿勢。
  static Pose get defaultPose => _bySlug[defaultPoseId]!;

  /// 依 slug 找姿勢；找不到時回傳預設姿勢（拍攝畫面用）。
  static Pose byIdOrDefault(String? id) => byId(id) ?? defaultPose;
}
"""


def group_key(p: dict) -> tuple[str, str]:
    """1 人姿勢依性別分組；多人姿勢依人數分組（2 人、3 人以上各一組）。"""
    if p["gender"] == "any":
        return (p["scene"], f"people{min(p.get('people', 1), 3)}")
    return (p["scene"], p["gender"])


def existing_tones() -> dict[str, str]:
    if not OUT.exists():
        return {}
    text = OUT.read_text()
    pattern = re.compile(r"slug: '([^']+)'.*?tone: StickerTone\.(\w+)", re.S)
    return dict(pattern.findall(text))


def main() -> None:
    catalog = json.loads(CATALOG.read_text())
    poses = catalog["poses"]
    known = existing_tones()
    tones: dict[str, str] = {}
    groups: dict[tuple[str, str], list[dict]] = {}
    for p in poses:
        groups.setdefault(group_key(p), []).append(p)
    for (scene, gender), group in groups.items():
        other = groups.get((scene, {"F": "M", "M": "F"}.get(gender, "")), [])
        head = [known[p["slug"]] for p in group[:2] if p["slug"] in known]
        other_head = [known[p["slug"]] for p in other[:2] if p["slug"] in known]
        cycle = head + [t for t in other_head if t not in head]
        cycle += [t for t in TONES if t not in cycle]
        cycle = cycle[:4]
        for i, p in enumerate(group):
            tones[p["slug"]] = known.get(p["slug"], cycle[i % 4])

    lines = [HEADER.format(count=len(poses))]
    for p in poses:
        people = p.get("people", 1)
        people_line = f"      people: {people},\n" if people != 1 else ""
        tags = p.get("tags")
        tags_line = f"      tags: {tags!r},\n" if tags else ""
        lines.append(
            "    Pose(\n"
            f"      slug: '{p['slug']}',\n"
            f"      scene: PoseScene.{p['scene']},\n"
            f"      gender: PoseGender.{GENDER[p['gender']]},\n"
            f"{people_line}{tags_line}"
            f"      difficulty: PoseDifficulty.{p['difficulty']},\n"
            f"      framing: PoseFraming.{p['framing']},\n"
            f"      style: PoseStyle.{STYLE[p['style']]},\n"
            f"      cameraAngle: CameraAngle.{CAMERA_ANGLE[p['camera_angle']]},\n"
            f"      tone: StickerTone.{tones[p['slug']]},\n"
            "    ),\n"
        )
    lines.append(FOOTER)
    OUT.write_text("".join(lines))
    print(f"已產生 {OUT.relative_to(REPO)}：{len(poses)} 式")


if __name__ == "__main__":
    main()
