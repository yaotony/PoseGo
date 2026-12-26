#!/usr/bin/env bash
# 從目前鎖定的 mediapipe_core／mediapipe_vision 套件複製 Google 要求隨 App 散布的
# NOTICE，更新 assets/licenses/。升級 mediapipe_vision 後執行一次並提交結果。
#
# 用法（在 mobile/ 目錄執行）：tool/update_third_party_notices.sh
#
# - mediapipe_NOTICE.gz：mediapipe_core third_party/NOTICE（開頭是 MediaPipe Tasks Privacy
#   Notice，後面是原生庫的第三方授權），約 2.3 MB 純文字，gzip 後約 200 KB。
# - opencv_carotene_NOTICES.txt：mediapipe_vision third_party/OPENCV_CAROTENE_NOTICES。
# - pose_landmarker_model_LICENSE.txt：Pose Landmarker 模型的授權（Apache-2.0，見模型卡
#   https://huggingface.co/litert-community/MediaPipe-PoseLandmarker-Lite ），全文取自 mediapipe_core 的 LICENSE。
# Flutter 會自動把每個套件的 LICENSE 放進授權頁，這裡只補它不會收的檔案。
set -euo pipefail

cd "$(dirname "$0")/.."

package_root() {
  python3 - "$1" <<'PY'
import json, sys, pathlib, urllib.parse
config = json.load(open('.dart_tool/package_config.json'))
for p in config['packages']:
    if p['name'] == sys.argv[1]:
        uri = urllib.parse.urlparse(p['rootUri'])
        path = urllib.parse.unquote(uri.path)
        if not uri.scheme:
            path = str((pathlib.Path('.dart_tool') / path).resolve())
        print(path)
        break
else:
    sys.exit(f'找不到套件 {sys.argv[1]}，請先執行 fvm flutter pub get')
PY
}

core="$(package_root mediapipe_core)"
vision="$(package_root mediapipe_vision)"
out=assets/licenses
mkdir -p "${out}"

gzip -9 -n -c "${core}/third_party/NOTICE" > "${out}/mediapipe_NOTICE.gz"
cp "${vision}/third_party/OPENCV_CAROTENE_NOTICES" "${out}/opencv_carotene_NOTICES.txt"
{
  echo "MediaPipe Pose Landmarker (lite) model"
  echo "Copyright Google LLC. Licensed under the Apache License, Version 2.0."
  echo "Model card: https://huggingface.co/litert-community/MediaPipe-PoseLandmarker-Lite"
  echo
  cat "${core}/LICENSE"
} > "${out}/pose_landmarker_model_LICENSE.txt"

echo "已更新 ${out}/（mediapipe_core $(basename "${core}")、mediapipe_vision $(basename "${vision}")）"
