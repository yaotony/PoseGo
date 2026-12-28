"""姿拍 PoseGo app icon（V3a：手指取景框＋彩色 PG）的唯一來源。

產生向量稿，再用 headless Chrome 轉成 PNG，輸出 iOS AppIcon 與 Android
legacy／adaptive icon。重跑：python3 design/app-icon/posego_icon.py
需要：Google Chrome、Pillow。
"""
from __future__ import annotations

import json
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
IOS_SET = ROOT / "mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset"
ANDROID_RES = ROOT / "mobile/android/app/src/main/res"

# 色票對應 mobile/lib/app/theme/posego_palette.dart；粉色漸層是 icon 專用例外。
INK = "#1F1A2E"
WHITE = "#FFFFFF"
YELLOW = "#FFD93D"
RED = "#FF4747"
GRAPE = "#8A5CFF"
BG_FROM, BG_TO = "#FF6FB8", "#FF5A7A"

S = 100  # 字母筆畫寬
P_D = "M -84 210 V -210 H 6 A 114 114 0 0 1 6 18 H -84"
G_D = "M 124 -124 A 175 175 0 1 0 175 4 H 118"
HEART = ("M0,35 C-55,-5 -50,-55 -25,-55 C-10,-55 0,-45 0,-32 "
         "C0,-45 10,-55 25,-55 C50,-55 55,-5 0,35 Z")
STAR = ("M0,-1 C0.12,-0.12 0.12,-0.12 1,0 C0.12,0.12 0.12,0.12 0,1 "
        "C-0.12,0.12 -0.12,0.12 -1,0 C-0.12,-0.12 -0.12,-0.12 0,-1 Z")
ROUND = 'fill="none" stroke-linecap="round" stroke-linejoin="round"'

# Android adaptive icon：108dp 畫布中只有中央 72dp 可見、66dp 為安全區。
ADAPTIVE_SCALE = 0.70


def letter(d: str, fill: str, edge: int = 30, ink: int = 10) -> str:
    """筆畫路徑做成貼紙：向下柔影、白色模切邊、墨線、填色。"""
    return (
        f'<path d="{d}" {ROUND} stroke="{INK}" stroke-opacity=".38" '
        f'stroke-width="{S + 2 * edge}" transform="translate(0 16)" filter="url(#soft)"/>'
        f'<path d="{d}" {ROUND} stroke="{WHITE}" stroke-width="{S + 2 * edge}"/>'
        f'<path d="{d}" {ROUND} stroke="{INK}" stroke-width="{S + 2 * ink}"/>'
        f'<path d="{d}" {ROUND} stroke="{fill}" stroke-width="{S}"/>'
    )


def heart(x: float, y: float, s: float, rot: float) -> str:
    return (
        f'<g transform="translate({x} {y}) rotate({rot}) scale({s})">'
        f'<path d="{HEART}" fill="{WHITE}" stroke="{WHITE}" stroke-width="{22 / s}" stroke-linejoin="round"/>'
        f'<path d="{HEART}" fill="{INK}" stroke="{INK}" stroke-width="{8 / s}" stroke-linejoin="round"/>'
        f'<path d="{HEART}" fill="{RED}"/>'
        f'<ellipse cx="-24" cy="-32" rx="9" ry="6" fill="{WHITE}" opacity=".85" transform="rotate(-30 -24 -32)"/>'
        "</g>"
    )


def star(x: float, y: float, r: float, fill: str, rot: float = 0) -> str:
    return f'<path d="{STAR}" fill="{fill}" transform="translate({x} {y}) rotate({rot}) scale({r})"/>'


def finger(x: float, y: float, rot: float) -> str:
    """比框手勢抽象成粗 L 角。"""
    d = "M 0 150 V 0 H 150"
    return (
        f'<g transform="translate({x} {y}) rotate({rot})">'
        f'<path d="{d}" {ROUND} stroke="{INK}" stroke-opacity=".3" stroke-width="84" '
        f'transform="translate(0 12)" filter="url(#soft)"/>'
        f'<path d="{d}" {ROUND} stroke="{WHITE}" stroke-width="84"/></g>'
    )


def artwork() -> str:
    return (
        finger(206, 226, -4) + finger(818, 798, 176)
        + f'<g transform="translate(400 530) rotate(-6) scale(.8)">{letter(P_D, GRAPE)}</g>'
        + f'<g transform="translate(640 490) rotate(6) scale(.8)">{letter(G_D, YELLOW)}</g>'
        + heart(618, 494, .78, -12)
        + star(770, 300, 30, YELLOW, 8) + star(272, 730, 18, WHITE) + star(842, 400, 12, WHITE)
    )


def svg(*, background: bool, foreground: bool, scale: float = 1.0) -> str:
    defs = (
        '<filter id="soft" x="-20%" y="-20%" width="140%" height="140%">'
        '<feGaussianBlur stdDeviation="9"/></filter>'
        f'<linearGradient id="bg" x1="0" y1="1" x2="1" y2="0">'
        f'<stop offset="0" stop-color="{BG_FROM}"/><stop offset="1" stop-color="{BG_TO}"/></linearGradient>'
    )
    body = '<rect width="1024" height="1024" fill="url(#bg)"/>' if background else ""
    if foreground:
        offset = 512 * (1 - scale)
        body += f'<g transform="translate({offset} {offset}) scale({scale})">{artwork()}</g>'
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
        f"<defs>{defs}</defs>{body}</svg>"
    )


def render(svg_text: str, out: Path, tmp: Path) -> Image.Image:
    src = tmp / f"{out.stem}.svg"
    src.write_text(svg_text)
    subprocess.run(
        [CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
         "--default-background-color=00000000", "--window-size=1024,1024",
         f"--screenshot={out}", src.as_uri()],
        check=True, capture_output=True,
    )
    return Image.open(out).convert("RGBA")


def save(img: Image.Image, path: Path, size: int, *, opaque: bool) -> None:
    resized = img.resize((size, size), Image.LANCZOS)
    if opaque:
        resized = resized.convert("RGB")  # App Store 不接受透明通道
    path.parent.mkdir(parents=True, exist_ok=True)
    resized.save(path, optimize=True)


def main() -> None:
    (HERE / "posego-icon.svg").write_text(svg(background=True, foreground=True))
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        full = render(svg(background=True, foreground=True), tmp / "full.png", tmp)
        fg = render(svg(background=False, foreground=True, scale=ADAPTIVE_SCALE), tmp / "fg.png", tmp)
        bg = render(svg(background=True, foreground=False), tmp / "bg.png", tmp)

    full.convert("RGB").save(HERE / "posego-icon-1024.png", optimize=True)

    contents = json.loads((IOS_SET / "Contents.json").read_text())
    for entry in contents["images"]:
        px = round(float(entry["size"].split("x")[0]) * int(entry["scale"].rstrip("x")))
        save(full, IOS_SET / entry["filename"], px, opaque=True)

    densities = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for name, k in densities.items():
        folder = ANDROID_RES / f"mipmap-{name}"
        save(full, folder / "ic_launcher.png", round(48 * k), opaque=True)
        save(fg, folder / "ic_launcher_foreground.png", round(108 * k), opaque=False)
        save(bg, folder / "ic_launcher_background.png", round(108 * k), opaque=True)

    anydpi = ANDROID_RES / "mipmap-anydpi-v26"
    anydpi.mkdir(exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        "</adaptive-icon>\n"
    )
    print("icons written")


if __name__ == "__main__":
    main()
