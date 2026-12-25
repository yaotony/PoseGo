#!/usr/bin/env bash
# 下載 spike 用的 Pose Landmarker 模型，並驗證 SHA-256。模型檔不進版控（.gitignore 已排除）。
#
# 用法（在 spike/pose_landmarker 目錄執行）：
#   tool/download_models.sh            # 只準備 lite（官方釘選版本，必要）
#   tool/download_models.sh full heavy # 另外下載 full、heavy（選用）
#
# - lite：交給 mediapipe_vision 的 `dart run mediapipe_core:bundle_models`，
#   它依 pubspec.yaml 的 hooks.user_defines 下載並以釘選的 SHA-256 驗證，寫入 assets/mediapipe/。
# - full／heavy：從 HuggingFace litert-community 的固定 revision 下載到 assets/models/
#   （mediapipe_vision 釘選 lite 也是用同一個來源）。模型卡說明檔案與 Google 官方 bucket
#   storage.googleapis.com/mediapipe-models 的 latest 位元組相同；2026-12-25 已實際比對 full 的 SHA-256。
#   注意：官方 bucket 的 .../float16/1/... 是另一個較舊的檔案，SHA-256 不同，不要混用。
#   https://huggingface.co/litert-community/MediaPipe-PoseLandmarker-Full
#   https://huggingface.co/litert-community/MediaPipe-PoseLandmarker-Heavy
#
# 這是建置前在開發機上執行的步驟；app 執行時不會下載任何東西。
set -euo pipefail

cd "$(dirname "$0")/.."

flutter_cmd() {
  if command -v fvm >/dev/null 2>&1; then fvm "$@"; else "$@"; fi
}

sha256_of() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    sha256sum "$1" | awk '{print $1}'
  fi
}

download() {
  local variant="$1" repo="$2" revision="$3" sha="$4"
  local url="https://huggingface.co/litert-community/${repo}/resolve/${revision}/pose_landmarker_${variant}.task"
  local out="assets/models/pose_landmarker_${variant}.task"
  if [[ -f "${out}" && "$(sha256_of "${out}")" == "${sha}" ]]; then
    echo "已存在且驗證通過：${out}"
    return
  fi
  echo "下載 ${variant}：${url}"
  curl -fL --retry 3 -o "${out}.part" "${url}"
  local actual
  actual="$(sha256_of "${out}.part")"
  if [[ "${actual}" != "${sha}" ]]; then
    echo "SHA-256 不符（預期 ${sha}，實際 ${actual}），已保留 ${out}.part 供檢查。" >&2
    exit 1
  fi
  mv "${out}.part" "${out}"
  echo "完成：${out}"
}

mkdir -p assets/models assets/mediapipe

echo "準備 lite（bundle_models）…"
flutter_cmd flutter pub get >/dev/null
flutter_cmd dart run mediapipe_core:bundle_models

for variant in "$@"; do
  case "${variant}" in
    lite) ;;  # 上面已處理
    full)
      download full MediaPipe-PoseLandmarker-Full e356612f3ba14ec42a14f14d0d7d0a14d450de59 \
        4eaa5eb7a98365221087693fcc286334cf0858e2eb6e15b506aa4a7ecdcec4ad
      ;;
    heavy)
      download heavy MediaPipe-PoseLandmarker-Heavy 8a9deee6a176119dbaf22006b4a1db71fd889d82 \
        64437af838a65d18e5ba7a0d39b465540069bc8aae8308de3e318aad31fcbc7b
      ;;
    *) echo "不認得的模型：${variant}（可用 lite、full、heavy）" >&2; exit 2 ;;
  esac
done

echo "模型準備完成。新增或移除模型後要重新建置 app。"
