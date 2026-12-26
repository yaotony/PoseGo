#!/usr/bin/env python3
"""產生構圖指南的範例圖（#77），輸出到 mobile/assets/guide/。

素材全部來自現有示範照（assets/poses/），不另外產圖：
- 景別：把同一張全身照裁成特寫、半身、七分、九分（4:5），全身用原圖。
- 裁切線示意：在示範照下緣畫紅線（✗ 切在關節）或綠線（✓ 切在中段）。
- 九宮格與水平線：疊格線與三分線。
- 修正前／修正後：重產前的原圖從 git 歷史取（#68、#73 的 commit），重產後用現在的圖。
- 其他技巧：直接用挑選過的示範照。

輸出 JPEG，最長邊 1080、品質 75。可重跑；要加圖改下方 SPEC。
用法：python3 assets/guide/tool/build_guide_images.py
"""

from __future__ import annotations

import io
import pathlib
import subprocess

from PIL import Image, ImageDraw

REPO = pathlib.Path(__file__).resolve().parents[3]
POSES = REPO / "assets" / "poses"
OUT = REPO / "mobile" / "assets" / "guide"
LONG_EDGE = 1080
QUALITY = 75

# 重產前原圖所在的 commit（#68 第一批在 591e158 之前、#73 第二批在 5900c17）。
BEFORE_COMMIT = {
    "beach-shell-palm": "591e158",
    "beach-sit-knees": "591e158",
    "beach-kneel-sunset": "591e158",
    "garden-flower-crown": "591e158",
    "beach-sunglasses-up": "591e158",
    "beach-palm-lean": "591e158",
    "mountain-peak-jump": "591e158",
    "cafe-balcony-rail": "5900c17",
    "other-maple-lean": "5900c17",
    "cafe-sketchbook": "5900c17",
    "other-haystack": "5900c17",
}

# 景別裁切用的全身照與身體位置（y，像素，原圖 832×1248）。
SHOT_PHOTO = "beach-look-back"
SHOT_CX = 430
SHOT_CROPS = {  # 名稱: (top, bottom)
    "shot-closeup": (190, 450),
    "shot-half": (200, 640),
    "shot-three-quarter": (190, 800),
    "shot-nine-tenths": (180, 1030),
}
RED = (255, 71, 71)
GREEN = (46, 204, 113)


def load(slug: str, commit: str | None = None) -> Image.Image:
    if commit:
        data = subprocess.run(
            ["git", "-C", str(REPO), "show", f"{commit}:assets/poses/{slug}.png"],
            check=True,
            capture_output=True,
        ).stdout
        return Image.open(io.BytesIO(data)).convert("RGB")
    return Image.open(POSES / f"{slug}.png").convert("RGB")


def save(name: str, im: Image.Image) -> None:
    im = im.copy()
    im.thumbnail((LONG_EDGE, LONG_EDGE))
    OUT.mkdir(parents=True, exist_ok=True)
    im.save(OUT / f"{name}.jpg", "JPEG", quality=QUALITY, optimize=True)


def crop_45(im: Image.Image, top: int, bottom: int, cx: int) -> Image.Image:
    h = bottom - top
    w = int(h * 0.8)
    left = max(0, min(im.width - w, cx - w // 2))
    return im.crop((left, top, left + w, bottom))


def hline(im: Image.Image, y: int, color: tuple[int, int, int], dash: bool = True) -> Image.Image:
    im = im.copy()
    dr = ImageDraw.Draw(im)
    width = max(4, im.width // 140)
    if dash:
        seg = im.width // 24
        for x in range(0, im.width, seg * 2):
            dr.line([(x, y), (min(x + seg, im.width), y)], fill=color, width=width)
    else:
        dr.line([(0, y), (im.width, y)], fill=color, width=width)
    return im


def grid(im: Image.Image, color=(255, 255, 255)) -> Image.Image:
    im = im.copy()
    dr = ImageDraw.Draw(im)
    w, h = im.size
    width = max(3, w // 240)
    for i in (1, 2):
        dr.line([(w * i // 3, 0), (w * i // 3, h)], fill=color, width=width)
        dr.line([(0, h * i // 3), (w, h * i // 3)], fill=color, width=width)
    return im


def main() -> None:
    base = load(SHOT_PHOTO)
    # 景別
    for name, (top, bottom) in SHOT_CROPS.items():
        save(name, crop_45(base, top, bottom, SHOT_CX))
    save("shot-full", base)
    save("shot-environment", load("mountain-arms-wide"))
    # 切關節：下緣切在膝蓋（✗）vs 大腿中段（✓）；腳踝（✗）vs 小腿中段（✓）
    knee = crop_45(base, 190, 905, SHOT_CX)
    save("cut-knee-bad", hline(knee, knee.height - 6, RED))
    thigh = crop_45(base, 190, 800, SHOT_CX)
    save("cut-thigh-good", hline(thigh, thigh.height - 6, GREEN))
    ankle = crop_45(base, 180, 1092, SHOT_CX)
    save("cut-ankle-bad", hline(ankle, ankle.height - 6, RED))
    calf = crop_45(base, 180, 1030, SHOT_CX)
    save("cut-calf-good", hline(calf, calf.height - 6, GREEN))
    # 三分法九宮格、水平線在上三分之一
    sit = load("beach-sit-knees")
    save("thirds-grid", grid(sit))
    foot = load("beach-footprints")
    save("horizon-third", hline(grid(foot), foot.height // 3, GREEN, dash=False))
    # 修正前／修正後
    for slug, commit in BEFORE_COMMIT.items():
        save(f"before-{slug}", load(slug, commit))
        save(f"after-{slug}", load(slug))
    # 直接選用的範例
    picks = {
        "subject-person": "beach-look-back",
        "subject-scene": "mountain-arms-wide",
        "foreground": "garden-smell-flower",
        "foreground-2": "garden-greenhouse",
        "lines-symmetry": "landmark-pillar-stand",
        "lines-symmetry-2": "garden-gazebo-pillar",
        "frame-arch": "landmark-arch-frame",
        "frame-garden": "garden-arch-stand",
        "center": "landmark-arch-exit",
        "center-2": "indoor-doorframe",
        "leading-steps": "city-steps-tote",
        "leading-trail": "mountain-trail-walk",
        "scale-big": "mountain-pole-backlit",
        "scale-big-2": "mountain-arms-wide",
        "angle-low": "landmark-back-look",
        "angle-low-2": "mountain-pole-backlit",
        "angle-eye": "cafe-pour-over",
        "angle-high": "beach-lie-towel",
        "angle-high-2": "cafe-latte-shot",
        "color-contrast": "other-snowman-scarf",
        "color-complement": "mountain-steps-turn",
        "color-same": "beach-kneel-sunset",
        "color-calm": "other-lantern-alley",
        "orient-portrait": "beach-look-back",
    }
    for name, slug in picks.items():
        save(name, load(slug))
    total = sum(f.stat().st_size for f in OUT.glob("*.jpg"))
    print(f"輸出 {len(list(OUT.glob('*.jpg')))} 張到 {OUT}，共 {total / 1024 / 1024:.1f} MB")


if __name__ == "__main__":
    main()
