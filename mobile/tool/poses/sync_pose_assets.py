#!/usr/bin/env python3
"""把 repo 根目錄 assets/poses/ 已到的示範照同步到 mobile/assets/poses/。

對 catalog.json 的每個 slug：
- 原圖 `<來源>/<slug>.png`（Gemini 輸出，常是 JPEG 資料只是副檔名 .png）
  → `mobile/assets/poses/3.0x/<slug>.jpg`（832×1248，3x 螢幕使用）。
  已是 JPEG 就直接複製改名；真的是 PNG 時用 macOS `sips` 轉成 JPEG。
- 縮圖 `<來源>/thumb/<slug>.jpg` → `mobile/assets/poses/<slug>.jpg`（240×360，1x）。
  沒有縮圖時用 `sips` 從原圖縮成 240 寬。

缺圖的 slug 只列出來，不會失敗；App 端缺圖時顯示佔位（PosePhoto 的 errorBuilder）。

用法：
    python3 mobile/tool/poses/sync_pose_assets.py [--from /path/to/repo/assets/poses]
"""

from __future__ import annotations

import argparse
import json
import pathlib
import shutil
import subprocess

MOBILE = pathlib.Path(__file__).resolve().parents[2]  # mobile/
REPO = MOBILE.parent
OUT = MOBILE / "assets" / "poses"
JPEG_MAGIC = b"\xff\xd8\xff"


def is_jpeg(path: pathlib.Path) -> bool:
    with path.open("rb") as f:
        return f.read(3) == JPEG_MAGIC


def sips(*args: str) -> None:
    subprocess.run(["sips", *args], check=True, capture_output=True)


def same(a: pathlib.Path, b: pathlib.Path) -> bool:
    return b.exists() and a.read_bytes() == b.read_bytes()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--from",
        dest="source",
        type=pathlib.Path,
        default=REPO / "assets" / "poses",
        help="示範照來源目錄（預設為 repo 根目錄的 assets/poses）",
    )
    args = parser.parse_args()
    source: pathlib.Path = args.source
    catalog = json.loads((REPO / "assets" / "poses" / "catalog.json").read_text())

    (OUT / "3.0x").mkdir(parents=True, exist_ok=True)
    synced, missing = [], []
    for pose in catalog["poses"]:
        slug = pose["slug"]
        original = source / f"{slug}.png"
        thumb = source / "thumb" / f"{slug}.jpg"
        hi = OUT / "3.0x" / f"{slug}.jpg"
        lo = OUT / f"{slug}.jpg"
        if not original.exists():
            missing.append(slug)
            continue
        if is_jpeg(original):
            if not same(original, hi):
                shutil.copyfile(original, hi)
        else:
            sips("-s", "format", "jpeg", str(original), "--out", str(hi))
        if thumb.exists():
            if not same(thumb, lo):
                shutil.copyfile(thumb, lo)
        else:
            sips("--resampleWidth", "240", str(hi), "--out", str(lo))
        synced.append(slug)

    print(f"已同步 {len(synced)} 張：{', '.join(synced) or '（無）'}")
    print(f"缺圖 {len(missing)} 張：{', '.join(missing) or '（無）'}")


if __name__ == "__main__":
    main()
