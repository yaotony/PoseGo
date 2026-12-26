#!/usr/bin/env python3
"""用 MediaPipe Pose Landmarker 對示範照抽 33 個關鍵點，寫到 mobile/assets/poses/landmarks.json（#81）。

App 用這些點在詳情頁畫骨架疊圖、把各部位局部放大、標構圖裁切線。
座標是正規化的 [x, y, visibility]（0～1，可能略超出畫面），每張 33 點，順序同 MediaPipe BlazePose。

需要 Python 3.12 與 mediapipe（3.14 還沒有 wheel）：
    uv venv -p 3.12 .venv-mp && uv pip install -p .venv-mp/bin/python mediapipe pillow
模型檔（pose_landmarker_heavy.task）第一次執行會自動下載到 assets/poses/tool/ 旁邊（已 gitignore）。

用法：.venv-mp/bin/python assets/poses/tool/extract_landmarks.py [--only slug ...]
可重跑；只處理有 .png 的 slug，偵測不到人的 slug 會列出並略過（App 退回火柴人）。
"""

from __future__ import annotations

import argparse
import json
import pathlib
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]  # assets/poses/
REPO = ROOT.parents[1]
OUT = REPO / "mobile" / "assets" / "poses" / "landmarks.json"
MODEL = pathlib.Path(__file__).resolve().parent / "pose_landmarker_heavy.task"
MODEL_URL = (
    "https://storage.googleapis.com/mediapipe-models/pose_landmarker/"
    "pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task"
)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", help="只處理這些 slug")
    args = ap.parse_args()

    try:
        import mediapipe as mp
        from mediapipe.tasks import python as mp_python
        from mediapipe.tasks.python import vision
    except ImportError:
        sys.exit("需要 mediapipe：見檔頭說明建立 Python 3.12 環境")
    if not MODEL.exists():
        print(f"下載模型到 {MODEL} …")
        urllib.request.urlretrieve(MODEL_URL, MODEL)

    catalog = json.loads((ROOT / "catalog.json").read_text())
    existing = json.loads(OUT.read_text()) if OUT.exists() else {}
    options = vision.PoseLandmarkerOptions(
        base_options=mp_python.BaseOptions(model_asset_path=str(MODEL)),
        running_mode=vision.RunningMode.IMAGE,
        num_poses=1,
    )
    landmarker = vision.PoseLandmarker.create_from_options(options)
    relaxed = vision.PoseLandmarker.create_from_options(
        vision.PoseLandmarkerOptions(
            base_options=mp_python.BaseOptions(model_asset_path=str(MODEL)),
            running_mode=vision.RunningMode.IMAGE,
            num_poses=1,
            min_pose_detection_confidence=0.1,
            min_pose_presence_confidence=0.1,
        )
    )
    missing: list[str] = []
    done = 0
    for p in catalog["poses"]:
        slug = p["slug"]
        if args.only and slug not in args.only:
            continue
        png = ROOT / f"{slug}.png"
        if not png.exists():
            continue
        image = mp.Image.create_from_file(str(png))
        result = landmarker.detect(image)
        if not result.pose_landmarks:
            # 多人合照（#101）預設門檻偶爾偵測不到，用較低的偵測門檻再試一次（仍取一人）。
            result = relaxed.detect(image)
        if not result.pose_landmarks:
            missing.append(slug)
            existing.pop(slug, None)
            continue
        existing[slug] = [
            [round(lm.x, 4), round(lm.y, 4), round(lm.visibility, 2)]
            for lm in result.pose_landmarks[0]
        ]
        done += 1
    OUT.write_text(json.dumps(dict(sorted(existing.items())), separators=(",", ":")) + "\n")
    print(f"寫入 {OUT}：{len(existing)} 張（本次 {done}），{OUT.stat().st_size // 1024} KB")
    if missing:
        print("偵測不到人：", ", ".join(missing))


if __name__ == "__main__":
    main()
