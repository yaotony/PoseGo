#!/usr/bin/env python3
"""把 Noto Sans TC 與 Archivo 的可變字型切成 App 內建的靜態子集字型。

為什麼要切：Noto Sans TC 完整可變字型約 11 MB。App 只內建常用字
（Big5 第一字面 5401 字）加上程式與 l10n 用到的每一個字，並固定成
設計系統用到的字重，總大小降到數 MB；缺字時 Flutter 會自動退回系統字型。

用法（需要 fonttools）：
    python3 -m venv /tmp/fontvenv && /tmp/fontvenv/bin/pip install fonttools
    /tmp/fontvenv/bin/python mobile/tool/fonts/build_fonts.py \
        --noto NotoSansTC[wght].ttf --archivo Archivo[wdth,wght].ttf

來源：https://github.com/google/fonts 的 ofl/notosanstc 與 ofl/archivo，
兩者皆為 SIL Open Font License 1.1（授權全文在 mobile/assets/fonts/）。
Noto Sans TC 的保留字型名稱為「Source」，子集後的字型名稱不含該字，符合 OFL。
新增大量罕用字的文案後請重跑本腳本。
"""

from __future__ import annotations

import argparse
import pathlib

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = pathlib.Path(__file__).resolve().parents[2]  # mobile/
OUT = ROOT / "assets" / "fonts"

# 設計系統用到的字重（DESIGN.md「字型」一節）。
NOTO_WEIGHTS = {500: "Medium", 700: "Bold", 900: "Black"}
# Archivo 窄體（wdth 87.5 = SemiCondensed），只用於大寫英文規格字與數字。
ARCHIVO_WIDTH = 87.5
ARCHIVO_WEIGHTS = {700: "Bold", 800: "ExtraBold", 900: "Black"}


def big5_level1() -> str:
    """Big5 常用國字（0xA440–0xC67E），共 5401 字。"""
    chars = []
    for lead in range(0xA4, 0xC7):
        for trail in list(range(0x40, 0x7F)) + list(range(0xA1, 0xFF)):
            if lead == 0xC6 and trail > 0x7E:
                break
            try:
                chars.append(bytes([lead, trail]).decode("big5"))
            except UnicodeDecodeError:
                pass
    return "".join(chars)


def project_chars() -> str:
    """程式碼與 l10n 檔裡出現的所有字元，確保介面文字一定在子集內。"""
    text = []
    for path in list((ROOT / "lib").rglob("*.dart")) + list(
        (ROOT / "lib" / "l10n").glob("*.arb")
    ):
        text.append(path.read_text(encoding="utf-8"))
    return "".join(sorted(set("".join(text))))


def ranges(*spans: tuple[int, int]) -> str:
    return "".join(chr(c) for a, b in spans for c in range(a, b + 1))


def subset_font(font: TTFont, text: str, out: pathlib.Path) -> None:
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    options.hinting = False
    sub = subset.Subsetter(options)
    sub.populate(text=text)
    sub.subset(font)
    font.save(out)
    print(f"{out.relative_to(ROOT)}: {out.stat().st_size / 1024:.0f} KB")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--noto", required=True, type=pathlib.Path)
    parser.add_argument("--archivo", required=True, type=pathlib.Path)
    args = parser.parse_args()

    latin = ranges((0x20, 0x7E), (0xA0, 0xFF), (0x2000, 0x206F), (0x20AC, 0x20AC))
    cjk = ranges((0x3000, 0x303F), (0x3100, 0x312F), (0xFF00, 0xFFEF))
    noto_text = latin + cjk + big5_level1() + project_chars()
    # Archivo 沒有中文字，只留拉丁字母、數字與標點。
    archivo_text = latin

    OUT.mkdir(parents=True, exist_ok=True)
    for weight, name in NOTO_WEIGHTS.items():
        font = instancer.instantiateVariableFont(
            TTFont(args.noto), {"wght": weight}, updateFontNames=False
        )
        subset_font(font, noto_text, OUT / f"NotoSansTC-{name}-subset.ttf")
    for weight, name in ARCHIVO_WEIGHTS.items():
        font = instancer.instantiateVariableFont(
            TTFont(args.archivo),
            {"wght": weight, "wdth": ARCHIVO_WIDTH},
            updateFontNames=False,
        )
        subset_font(font, archivo_text, OUT / f"ArchivoSemiCondensed-{name}.ttf")


if __name__ == "__main__":
    main()
