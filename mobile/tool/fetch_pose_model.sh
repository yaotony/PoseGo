#!/usr/bin/env bash
# 下載即時教練用的 MediaPipe Pose Landmarker lite 模型（Apache-2.0），打包進 App。
#
# 用法（在 mobile/ 目錄執行）：
#   tool/fetch_pose_model.sh          # 下載並驗證，寫入 assets/mediapipe/
#   tool/fetch_pose_model.sh --check  # 只檢查 assets/mediapipe/ 是否與 pubspec 列的模型一致（CI 用）
#
# 交給 mediapipe_vision 的 `dart run mediapipe_core:bundle_models`：它依 pubspec.yaml 的
# hooks.user_defines.mediapipe_vision.models 下載官方釘選的模型（HuggingFace litert-community
# 固定 revision），以釘選的 SHA-256 驗證後寫入 assets/mediapipe/（檔名是 SHA-256）。
# 模型約 5.8 MB，不進版控（.gitignore 已排除）。這是建置前在開發機或 CI 執行的步驟；
# App 執行時不會下載任何東西。沒有模型時 App 照常可拍照，拍攝畫面顯示「即時教練暫停」。
set -euo pipefail

cd "$(dirname "$0")/.."

flutter_cmd() {
  if command -v fvm >/dev/null 2>&1 && [[ -f .fvmrc ]]; then fvm "$@"; else "$@"; fi
}

mkdir -p assets/mediapipe
flutter_cmd flutter pub get >/dev/null
flutter_cmd dart run mediapipe_core:bundle_models "$@"
