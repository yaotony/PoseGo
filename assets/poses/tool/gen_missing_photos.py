#!/usr/bin/env python3
"""用本地 gemini-webapi-server（gemini-media MCP 背後同一個服務）補產 catalog.json 缺的示範照。

對每個缺 `assets/poses/<slug>.png` 的姿勢，依 `pose` 描述產一張直式 2:3 合成照，
存成 `<slug>.png` 並附 `<slug>.png.json`（與既有示範照同格式）。

- 每張產圖前先查 GET /v1/usage；5 小時視窗剩餘額度不足一張時，睡到 resets_at 再繼續。
- 產圖失敗（網路或 5xx）重試 3 次；仍失敗就跳過，最後列出。
- 可重跑：已有的圖不會重產。

API key 讀 GEMINI_API_KEY，否則讀 gemini-webapi-server repo 的 .env（API_KEY=）。

用法：
    python3 assets/poses/tool/gen_missing_photos.py [--scene garden ...] [--limit N] [--dry-run]
產完執行 `python3 mobile/tool/poses/sync_pose_assets.py` 同步到 App。
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]  # assets/poses/
CATALOG = ROOT / "catalog.json"
API_BASE = os.getenv("GEMINI_API_BASE", "http://127.0.0.1:8765").rstrip("/")
SERVER_REPO = pathlib.Path(os.getenv("GEMINI_SERVER_REPO", "/Volumes/ExSSD/src/gemini-webapi-server"))
IMAGE_COST = 20  # 平均一張約 15 credits，留餘裕
GENDER_WORD = {"F": "年輕女性", "M": "年輕男性"}
# 多人姿勢（#101）：gender 為 any，人數與組合另外描述。
PEOPLE_WORD = {2: "兩位", 3: "三位以上（人數以姿勢描述為準）"}
SCENE_WORD = {
    "beach": "海邊沙灘",
    "mountain": "山區步道",
    "city": "城市街頭",
    "garden": "花園",
    "cafe": "咖啡廳",
    "landmark": "旅遊地標景點",
    "indoor": "居家室內",
    "other": "戶外生活場景",
    "gesture": "乾淨的室內或戶外背景",  # 手勢場景（#103）：背景越單純越不干擾手勢
}


def api_key() -> str:
    if key := os.getenv("GEMINI_API_KEY"):
        return key
    env = SERVER_REPO / ".env"
    if env.is_file():
        for line in env.read_text().splitlines():
            if line.startswith("API_KEY="):
                return line.split("=", 1)[1].strip().strip('"').strip("'")
    sys.exit("找不到 API key：設定 GEMINI_API_KEY 或 gemini-webapi-server/.env 的 API_KEY")


def request(method: str, path: str, body: dict | None = None, timeout: int = 600) -> dict:
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        f"{API_BASE}{path}",
        data=data,
        method=method,
        headers={"Authorization": f"Bearer {api_key()}", "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read())


# 景別與裁切規則依 App 的構圖指南（mobile/lib/shared/guides/composition_guide_zh.dart，#66／#68）。
FRAMING_RULE = {
    "full": (
        "全身入鏡：頭頂上方留一點空間，雙腳完整在畫面內且靠近畫面下緣，腳底下方不要留大片地面；"
        "不可在腳踝、膝蓋或任何關節處裁切。"
    ),
    "half": (
        "半身入鏡（腰部以上）：畫面下緣切在腰或大腿中段，不可切在胯部、手肘或手腕；"
        "頭頂上方留一點空間，不可剛好切在脖子。"
    ),
}
COMPOSITION_RULE = (
    "構圖依三分法：人物放在畫面左或右三分之一的直線上，眼睛約在上三分之一，另一側留白給場景；"
    "有海平線或地平線時放在畫面上或下三分之一，保持水平不歪斜，不可切過脖子或頭；"
    "人物頭部正後方不要有電線桿、路燈、樹幹等直立物。"
)


# 場景補充：海邊的海平線最常落在脖子高度（#68 審核 16 張不通過有 11 張是這個原因），要特別指定相機高度。
_HORIZON = "相機高度低於人物肩膀，{line}落在人物胸口以下或完全在頭頂上方，絕不經過臉、下巴或脖子。"
SCENE_RULE = {
    "beach": _HORIZON.format(line="海平線"),
    "mountain": _HORIZON.format(line="遠山稜線或地平線"),
    "landmark": _HORIZON.format(line="遠方天際線或水平線"),
    "other": _HORIZON.format(line="地平線、樹線或遠方稜線"),
}


# 多人姿勢（#101）：每個人都要完整入鏡，每個人都要符合單人的裁切與背景規則。
MULTI_RULE = (
    "全員完整入鏡，每個人都不在關節處（腳踝、膝蓋、手肘、手腕）裁切，"
    "沒有人被另一個人完全擋住，每個人的臉都清楚可見，每個人的頭部正後方都沒有電線桿、樹幹等直立物；"
    "拍攝距離拉遠，整組人物集中在畫面中央約 65% 的寬度內，最左與最右的人距離畫面左右邊緣至少留 15% 的空白，肩膀、手臂與手肘都完整在畫面內，手臂向外伸展時也不碰到邊緣；"
    "畫面中的人數與姿勢描述一致，所有人物皆為成年人，彼此的互動自然。"
)
# 多人時每個人的頭高不同，水平線更容易穿過其中一人的臉或脖子（#101 第一輪審核 beach 6 張有 4 張不通過），規則要對每個人成立。
MULTI_HORIZON = (
    "相機放得很低（約人物腰部高度）並略微仰拍，{line}必須完全落在所有人物的胸口以下，"
    "或完全高於所有人的頭頂；不可經過任何一個人的頭、臉、下巴或脖子（較高與較矮的人都要檢查），"
    "不要讓任何人的臉剛好在{line}的高度。"
)
MULTI_LINE = {
    "mountain": "遠山稜線或地平線",
    "landmark": "遠方天際線或水平線",
    "beach": "海平線",
    "other": "地平線、樹線或遠方稜線",
}


# 手勢場景（#103）第一輪審核：水平線（遠山、海面）穿過人臉是最常見的不通過原因，
# 手勢場景的背景不需要風景，直接要求單純背景。
GESTURE_BACKGROUND = (
    "背景只用單純的素色牆面、整齊的樹籬、柔焦的綠色植栽或乾淨的天空，"
    "不要出現海、湖、遠山、地平線、屋簷或欄杆等橫向的線條；背景要柔焦虛化，"
    "任何背景線條都不可穿過任何一個人的頭、臉、下巴或脖子。"
)


def multi_horizon(scene: str) -> str:
    if scene == "gesture":
        return GESTURE_BACKGROUND
    if scene in MULTI_LINE:
        return MULTI_HORIZON.format(line=MULTI_LINE[scene])
    return "背景的水平線、窗框或桌面邊線不可穿過任何一個人的頭、臉、下巴或脖子。"


# 手勢場景（#103）：手勢是畫面主角，手指要清楚、不被遮住。
GESTURE_RULE = (
    "手勢要清楚可見：手指數量與形狀正確、手指不被遮住也不互相糊在一起，"
    "做手勢的手舉在臉旁或胸前、不被帽子、頭髮或他人身體擋住；"
    "拍攝距離拉遠，整組人物只佔畫面寬度的約 65%，左右兩側各留至少 15% 的空白背景，"
    "所有人的肩膀、手臂與手肘都完整在畫面內，不碰到也不被左右邊緣切掉。"
)


def build_multi_prompt(p: dict) -> str:
    framing = FRAMING_RULE["half" if p.get("framing") == "half" else "full"]
    if p.get("framing") == "half":
        # #101 第二輪審核：半身常拍到膝蓋與小腿，下緣要明確卡在腰。
        framing += "畫面下緣必須在腰部附近，膝蓋、小腿與桌下的腿都不可入鏡。"
    composition = COMPOSITION_RULE.replace("人物放在", "整組人物放在").replace("人物頭部", "每個人的頭部")
    group = f"{PEOPLE_WORD[min(p['people'], 3)]}模特兒（男女皆可的自然組合；姿勢描述已指定關係或性別時以描述為準）"
    return (
        f"寫實攝影風格的多人合照示範照，{group}在{SCENE_WORD[p['scene']]}。"
        f"姿勢與互動：{p['pose']}。{framing}{MULTI_RULE}{composition}"
        f"{multi_horizon(p['scene'])}"
        f"{GESTURE_RULE if p['scene'] == 'gesture' else ''}"
        "自然光，真實相機拍攝質感，直式 2:3，背景乾淨不雜亂，每個人的四肢數量正確不扭曲，"
        "畫面中不要任何文字或浮水印。"
    )


def build_prompt(p: dict) -> str:
    if p.get("people", 1) > 1:
        return build_multi_prompt(p)
    framing = FRAMING_RULE["half" if p.get("framing") == "half" else "full"]
    return (
        f"寫實攝影風格的人像示範照，一位{GENDER_WORD[p['gender']]}模特兒在{SCENE_WORD[p['scene']]}。"
        f"姿勢：{p['pose']}。{framing}{COMPOSITION_RULE}{SCENE_RULE.get(p['scene'], '')}"
        "自然光，真實相機拍攝質感，直式 2:3，背景乾淨不雜亂，四肢數量正確不扭曲，"
        "畫面中不要任何文字或浮水印。"
    )


def wait_for_quota(log) -> None:
    while True:
        try:
            usage = request("GET", "/v1/usage", timeout=60)
        except (urllib.error.URLError, OSError) as exc:
            log(f"查額度失敗，60 秒後重試：{exc}")
            time.sleep(60)
            continue
        win = usage.get("windows", {})
        short = min(win.values(), key=lambda w: w.get("remaining", 0)) if win else None
        if not short or short.get("remaining", 0) >= IMAGE_COST:
            return
        resets = dt.datetime.fromisoformat(short["resets_at"])
        delay = max(60, (resets - dt.datetime.now(dt.timezone.utc)).total_seconds() + 30)
        log(f"額度剩 {short.get('remaining')}，等到 {resets.astimezone().strftime('%H:%M')} 再繼續（{int(delay)} 秒）")
        time.sleep(delay)


def generate(p: dict, out: pathlib.Path, log) -> bool:
    prompt = build_prompt(p)
    for attempt in range(1, 4):
        wait_for_quota(log)
        try:
            resp = request("POST", "/v1/images/generations", {"prompt": prompt, "size": "832x1248", "n": 1})
            item = resp["data"][0]
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode(errors="replace")[:300]
            log(f"  第 {attempt} 次失敗 HTTP {exc.code}：{detail}")
            time.sleep(120 if exc.code == 429 else 20 * attempt)
            continue
        except (urllib.error.URLError, OSError, KeyError, IndexError) as exc:
            log(f"  第 {attempt} 次失敗：{exc}")
            time.sleep(20 * attempt)
            continue
        out.write_bytes(base64.b64decode(item["b64_json"]))
        meta = {
            "pose": p["name"],
            "scene": p["scene"],
            "gender": p["gender"],
            "people": p.get("people", 1),
            "origin": "synthetic",
            "generator": "Gemini via gemini-webapi-server (gemini-media)",
            "generated": dt.date.today().isoformat(),
            "prompt": prompt,
            "note": "示範照為 AI 合成，上架前需以真人授權照替換",
        }
        out.with_suffix(".png.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1) + "\n")
        return True
    return False


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--scene", action="append", help="只產這些場景（可重複）")
    ap.add_argument("--limit", type=int, default=0, help="最多產幾張（0 = 全部）")
    ap.add_argument("--dry-run", action="store_true", help="只列出要產的 slug 與提示詞")
    ap.add_argument(
        "--redo",
        action="append",
        default=[],
        help="重產這些 slug（可重複，或給一個每行一個 slug 的檔案路徑）；舊圖先搬到 assets/poses/_replaced/",
    )
    args = ap.parse_args()

    catalog = json.loads(CATALOG.read_text())
    redo: set[str] = set()
    for item in args.redo:
        path = pathlib.Path(item)
        redo.update(path.read_text().split() if path.is_file() else [item])
    if redo:
        todo = [p for p in catalog["poses"] if p["slug"] in redo]
        missing = redo - {p["slug"] for p in todo}
        if missing:
            sys.exit(f"--redo 的 slug 不在 catalog.json：{', '.join(sorted(missing))}")
    else:
        todo = [
            p
            for p in catalog["poses"]
            if not (ROOT / f"{p['slug']}.png").exists() and (not args.scene or p["scene"] in args.scene)
        ]
    if args.limit:
        todo = todo[: args.limit]

    def log(msg: str) -> None:
        print(f"[{dt.datetime.now().strftime('%H:%M:%S')}] {msg}", flush=True)

    log(f"待產 {len(todo)} 張")
    if args.dry_run:
        for p in todo:
            print(p["slug"], "|", build_prompt(p))
        return

    failed: list[str] = []
    for i, p in enumerate(todo, 1):
        out = ROOT / f"{p['slug']}.png"
        log(f"({i}/{len(todo)}) {p['slug']} {p['name']}")
        # 重產：先產到暫存檔，成功才把舊圖搬到 _replaced/ 再換上，失敗時舊圖不動。
        target = ROOT / "_redo" / f"{p['slug']}.png" if redo else out
        target.parent.mkdir(exist_ok=True)
        ok = generate(p, target, log)
        if ok and redo:
            backup = ROOT / "_replaced"
            backup.mkdir(exist_ok=True)
            for old in (out, out.with_suffix(".png.json")):
                if old.exists():
                    old.replace(backup / old.name)
            target.replace(out)
            target.with_suffix(".png.json").replace(out.with_suffix(".png.json"))
        if not ok:
            failed.append(p["slug"])
            log(f"  跳過 {p['slug']}")
    log(f"完成：成功 {len(todo) - len(failed)}，失敗 {len(failed)}")
    if failed:
        print("失敗 slug：", ", ".join(failed))
        sys.exit(1)


if __name__ == "__main__":
    main()
