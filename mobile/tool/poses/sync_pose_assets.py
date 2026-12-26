#!/usr/bin/env python3
"""把示範照來源目錄（預設 repo 根目錄 assets/poses/）已到的圖壓縮後同步到 mobile/assets/poses/。

對 catalog.json 的每個 slug，若來源有 `<slug>.png`（Gemini 輸出，常是 JPEG 資料只是
副檔名 .png）：
- `mobile/assets/poses/3.0x/<slug>.jpg`：最長邊縮到 1080（不放大）、JPEG 品質 75，
  3x 螢幕使用；2x 螢幕也會挑這張。每張約 100 到 200 KB。
- `mobile/assets/poses/<slug>.jpg`：最長邊 360、JPEG 品質 75，1x 縮圖。

320 張原圖照原樣打包約 100 MB，壓縮後約 40 到 55 MB（issue #52 上限 60 MB）。
輸出比來源新時跳過，重跑只處理新到或更新的圖。缺圖的 slug 只列出來，不會失敗；
App 端缺圖時顯示佔位（`PosePhoto` 的 errorBuilder）。

壓縮用 Pillow（`pip install pillow`）；沒有 Pillow 時改用 macOS 內建的 `sips`。

用法：
    python3 mobile/tool/poses/sync_pose_assets.py [--from /path/to/assets/poses] [--force]
"""

from __future__ import annotations

import argparse
import json
import pathlib
import subprocess

MOBILE = pathlib.Path(__file__).resolve().parents[2]  # mobile/
REPO = MOBILE.parent
OUT = MOBILE / "assets" / "poses"
HI_LONG_EDGE = 1080
LO_LONG_EDGE = 360
QUALITY = 75

try:
    from PIL import Image, ImageOps
except ImportError:  # pragma: no cover - 沒有 Pillow 時退回 sips
    Image = None


def compress(src: pathlib.Path, dst: pathlib.Path, long_edge: int) -> None:
    """把 src 縮到最長邊 long_edge（不放大），存成品質 QUALITY 的 JPEG。"""
    dst.parent.mkdir(parents=True, exist_ok=True)
    if Image is not None:
        with Image.open(src) as im:
            im = ImageOps.exif_transpose(im).convert("RGB")
            im.thumbnail((long_edge, long_edge), Image.Resampling.LANCZOS)
            im.save(dst, "JPEG", quality=QUALITY, optimize=True, progressive=True)
        return
    subprocess.run(
        [
            "sips",
            "-s", "format", "jpeg",
            "-s", "formatOptions", str(QUALITY),
            "-Z", str(long_edge),
            str(src),
            "--out", str(dst),
        ],
        check=True,
        capture_output=True,
    )  # fmt: skip


def fresh(src: pathlib.Path, dst: pathlib.Path) -> bool:
    return dst.exists() and dst.stat().st_mtime >= src.stat().st_mtime


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--from",
        dest="source",
        type=pathlib.Path,
        default=REPO / "assets" / "poses",
        help="示範照來源目錄（預設為 repo 根目錄的 assets/poses）",
    )
    parser.add_argument("--force", action="store_true", help="全部重新壓縮")
    args = parser.parse_args()
    source: pathlib.Path = args.source
    catalog = json.loads((REPO / "assets" / "poses" / "catalog.json").read_text())

    synced, skipped, missing = [], [], []
    for pose in catalog["poses"]:
        slug = pose["slug"]
        original = source / f"{slug}.png"
        if not original.exists():
            missing.append(slug)
            continue
        hi = OUT / "3.0x" / f"{slug}.jpg"
        lo = OUT / f"{slug}.jpg"
        if not args.force and fresh(original, hi) and fresh(original, lo):
            skipped.append(slug)
            continue
        compress(original, hi, HI_LONG_EDGE)
        compress(original, lo, LO_LONG_EDGE)
        synced.append(slug)

    total = len(catalog["poses"])
    size = sum(f.stat().st_size for f in OUT.rglob("*.jpg"))
    print(f"新壓縮 {len(synced)} 張：{', '.join(synced) or '（無）'}")
    print(f"已是最新 {len(skipped)} 張")
    print(f"缺圖 {len(missing)} 張（共 {total} 式）：{', '.join(missing) or '（無）'}")
    print(f"mobile/assets/poses 示範照合計 {size / 1024 / 1024:.1f} MB")


if __name__ == "__main__":
    main()
