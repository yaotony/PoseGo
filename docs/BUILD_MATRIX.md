# Build Matrix

記錄 Phase 0 實際建置與測試過的工具版本。升級任何一項都要透過 PR，並更新本表。

最後更新：2026-12-25（issue #31 導入 MediaPipe：Android minSdk 28、即時教練支援與降級規則；issue #11 補齊後端、服務、主要套件與 CI 版本；Flutter／iOS／Android 段落來自 issue #8）

版本來源：後端讀 `backend/pyproject.toml` 與 `backend/uv.lock`；服務映像讀 `docker-compose.yml`、`.github/workflows/backend-ci.yml`、`backend/tests/conftest.py`，實際 patch 版本讀本機已拉取映像的環境變數；Flutter 套件讀 `mobile/pubspec.yaml` 與 `mobile/pubspec.lock`；CI 讀 `.github/workflows/`。

## 後端（Python）

| 項目 | 要求（`pyproject.toml`） | 實際版本 | 備註 |
|---|---|---|---|
| Python | `>=3.12,<3.13` | 本機 CPython 3.12.12（uv 管理）；Docker 基底 `python:3.12-slim` 本機映像為 3.12.16 | `uv.lock` 記錄 `requires-python = "==3.12.*"`；CI 以 `setup-uv` 指定 `"3.12"`，實際 patch 版本未記錄（CI 尚未執行，見下方） |
| uv | — | 0.9.16（Homebrew，本機） | CI 由 `astral-sh/setup-uv` 安裝 |
| FastAPI | `>=0.115,<1.0` | 0.168.4 | |
| Starlette | （FastAPI 依賴） | 1.11.2 | |
| Pydantic | （FastAPI、pydantic-settings 依賴） | 2.14.4（pydantic-core 2.50.5） | |
| pydantic-settings | `>=2.5,<3.0` | 2.16.4 | |
| SQLAlchemy | `>=2.0,<3.0` | 2.1.10 | |
| Alembic | `>=1.13,<2.0` | 1.20.1 | |
| psycopg | `psycopg[binary]>=3.2,<4.0` | 3.3.11（psycopg-binary 3.3.11） | |
| redis-py | `>=5.0,<7.0` | 6.4.0 | |
| uvicorn | `uvicorn[standard]>=0.30,<1.0` | 0.58.0 | |
| pytest | `>=8.0,<9.0`（dev） | 8.4.2 | |
| httpx | `>=0.27,<1.0`（dev） | 0.29.0 | |
| ruff | `>=0.6`（dev） | 0.17.8 | |
| mypy | `>=1.11`（dev） | 2.5.0 | |
| testcontainers | `testcontainers[postgres]>=4.8`（dev） | 4.16.0 | |

`backend/requirements.txt` 由 `uv.lock` 匯出（不含 hash），Docker 映像內的版本與上表一致。

## 服務與容器映像

| 服務 | 使用的 tag | 本機映像的實際版本 | 使用位置 |
|---|---|---|---|
| PostgreSQL | `postgres:17` | 17.12（`PG_VERSION=17.12-1.pgdg13+1`，digest `sha256:00bac32e99d4…`） | `docker-compose.yml`、`backend-ci.yml` service container、`backend/tests/conftest.py`（testcontainers） |
| Redis | `redis:7.4` | 7.4.12（`REDIS_VERSION=7.4.12`，digest `sha256:19f8c410eb39…`） | `docker-compose.yml`、`backend-ci.yml` service container |
| API 基底映像 | `python:3.12-slim` | 3.12.16（`PYTHON_VERSION=3.12.16`，digest `sha256:191083cdf6c7…`） | `backend/Dockerfile` |
| Docker Engine | — | 29.9.3（本機） | |

> 以上 tag 都是浮動的 major／minor tag，CI 與其他機器拉到的 patch 版本可能不同。TECHNICAL_DECISIONS §6 要求上線前改以 digest 固定。

## OpenAPI 工具

| 項目 | 版本 | 備註 |
|---|---|---|
| Redocly CLI | 2.99.0 | `Makefile` 以 `npx --yes @redocly/cli@2.99.0` 固定 |
| Node.js | CI：20（`setup-node`）；本機：v26.12.1 | |

## 實測結果：後端（2026-12-25，本機）

| 指令（在 `backend/` 執行） | 結果 |
|---|---|
| `uv sync --locked` | 成功 |
| `uv run python --version` | Python 3.12.12 |
| `uv run pytest -q -rs` | 29 個測試全部通過（migration 測試以 testcontainers 起 `postgres:17`） |

## Flutter／Dart

| 項目 | 版本 | 備註 |
|---|---|---|
| Flutter | 3.47.6（stable，framework revision `5fc346839b`） | 以 FVM 固定，見 `mobile/.fvmrc` |
| Dart | 3.13.5 | 隨 Flutter 附帶 |
| DevTools | 2.60.0 | 隨 Flutter 附帶 |
| FVM | 4.4.0（Homebrew） | |

> 寫這份文件時 FVM 列出的最新 stable 為 3.50.4（2026-12-21）。本專案先固定在本機已驗證的 3.47.6，升級另開 issue。

## Flutter 主要套件（`mobile/pubspec.lock`）

| 套件 | 要求（`pubspec.yaml`） | 解析版本 | 備註 |
|---|---|---|---|
| camera | `^0.12.2` | 0.12.2 | 子套件：camera_android_camerax 0.7.6+5、camera_avfoundation 0.11.1、camera_platform_interface 2.15.1；Android manifest 移除它合併進來的 `RECORD_AUDIO`；`WRITE_EXTERNAL_STORAGE` 改限定 `maxSdkVersion=28`（見 gal） |
| gal | `^3.0.2` | 3.0.2 | 把照片新增到系統相簿（pub.dev 160/160 分、近 30 天下載約 88 萬）；只請求新增權限；Android 10 以上走 MediaStore 不需權限，Android 9 以下才需 `WRITE_EXTERNAL_STORAGE`（`maxSdkVersion=28`）；iOS 用 `NSPhotoLibraryAddUsageDescription` |
| go_router | `^18.2.1` | 18.2.1 | |
| intl | `^0.20.3` | 0.20.3 | |
| mediapipe_vision | `^0.7.0` | 0.7.0 | Google 官方（`google.dev`，Apache-2.0）；帶入 mediapipe_core 0.7.0，釘選 MediaPipe 原生庫 1.4.0。build hook 在建置時從 `storage.googleapis.com` 下載原生庫。要求 Android 9（API 28）、iOS 15、Flutter 3.44 以上 |
| path_provider | `^2.1.7` | 2.1.7 | 子套件：path_provider_android 2.3.2、path_provider_foundation 2.6.1；取得 App 私有的 Application Support 目錄存放照片 |
| permission_handler | `^13.1.1` | 13.1.1 | 子套件：permission_handler_android 14.2.1、permission_handler_apple 9.7.0、permission_handler_platform_interface 4.5.0 |
| flutter_lints | `^6.0.0`（dev） | 6.0.0 | |
| camera_platform_interface | `^2.15.1`（dev） | 2.15.1 | 測試建立假的 `CameraImage` 用 |
| flutter_localizations、flutter_test | SDK | 隨 Flutter 3.47.6 | |

`pubspec.lock` 的 SDK 限制：Dart `>=3.13.5 <4.0.0`、Flutter `>=3.47.0`。App 版本 `0.1.0+1`。

## iOS

| 項目 | 版本 | 備註 |
|---|---|---|
| macOS | 26.6.2（25G83） | Apple Silicon |
| Xcode | 26.4（17E192） | |
| Swift | 6.3 | |
| iOS 最低版本 | 15.0 | `IPHONEOS_DEPLOYMENT_TARGET` |
| 外掛整合 | Swift Package Manager | Flutter 3.47 預設；專案沒有 Podfile |
| CocoaPods | 1.16.2 | 本機有安裝，目前未使用 |
| 模擬器架構 | 只有 arm64 | `mediapipe_vision` 沒有 Intel 模擬器（x86_64）的原生庫，`ios/Flutter/Debug.xcconfig`、`Release.xcconfig` 設 `EXCLUDED_ARCHS[sdk=iphonesimulator*] = i386 x86_64`；Intel Mac 無法在模擬器執行 |

## Android

| 項目 | 版本 | 備註 |
|---|---|---|
| Android SDK | `/opt/homebrew/share/android-commandlinetools`（Homebrew command line tools） | platform android-37.0、build-tools 36.0.0 |
| compileSdk | 37 | permission_handler_android 要求（`pubspec.lock` 解析為 14.2.1），見 `mobile/android/app/build.gradle.kts` |
| targetSdk／minSdk | 36／28 | targetSdk 沿用 Flutter 3.47.6 預設值；minSdk 自 issue #31 起由 24 提高到 28（`mediapipe_vision` 要求 Android 9），Android 7–8 裝置無法安裝 |
| NDK | 28.2.13676358 | Flutter 預設值 |
| Android Gradle Plugin | 9.1.0 | |
| Kotlin | 2.4.0 | |
| Gradle | 9.3.1 | |
| JDK | Temurin 17.0.18 | Flutter 設定的 JDK（`flutter config --jdk-dir`） |

本機 `flutter doctor` 顯示「Some Android licenses not accepted」，不影響下列建置。CI 見 `.github/workflows/mobile-ci.yml`（Flutter 版本須與 `mobile/.fvmrc` 一致）；下列為本機結果。

## 實測結果：Mobile（2026-12-25，本機）

| 指令（在 `mobile/` 執行） | 結果 |
|---|---|
| `fvm flutter analyze` | No issues found |
| `fvm flutter test` | 27 個測試全部通過（2026-12-25 Phase 0 驗收複驗，`main` @ `6853c77`；issue #8 當時為 14 個） |
| `fvm flutter build ios --no-codesign --debug` | 成功，`build/ios/iphoneos/Runner.app` |
| `fvm flutter build ios --no-codesign --release` | 成功（16.2MB） |
| `fvm flutter build apk --debug` | 成功，`build/app/outputs/flutter-apk/app-debug.apk` |
| `fvm flutter build apk --release` | 成功（49.2MB；仍用 debug 簽章，正式簽章待設定） |

## CI（`.github/workflows/`）

| Workflow | Job | Runner | 主要工具 |
|---|---|---|---|
| `backend-ci.yml` | quality、test、openapi、docker、requirements-sync | `ubuntu-latest` | Python 3.12（setup-uv）、Node 20、service container `postgres:17`、`redis:7.4` |
| `mobile-ci.yml` | analyze-test、build-android | `ubuntu-latest` | Flutter 3.47.6（stable，與 `mobile/.fvmrc` 比對）、Temurin 17 |
| `mobile-ci.yml` | build-ios | `macos-15` | Flutter 3.47.6，`--no-codesign` |
| `security.yml` | dependency-review（僅 PR）、secret-scan | `ubuntu-latest` | gitleaks |

Actions 皆以完整 commit SHA pin，下表為 SHA 後註解的版本：

| Action | 版本 | Commit SHA |
|---|---|---|
| actions/checkout | v7.0.1 | `3d3c42e5aac5ba805825da76410c181273ba90b1` |
| astral-sh/setup-uv | v10.4.2 | `36300bab3f61b84e19f32b6bd26b7897f3c7e951` |
| actions/setup-node | v7.2.0 | `8fccf151e3ba8038c300f83b40c8fd1e94f9c5ce` |
| actions/setup-java | v6.3.0 | `d1374f8ac74474200d16ef8ecee22c7ae7a51880` |
| subosito/flutter-action | v2.24.0 | `65e5822761c45b7f5db6a348c78e39e77e3ff2dc` |
| actions/upload-artifact | v7.0.2 | `cf430e030ddbb5b0abf93d22962f4752f3646cd9` |
| actions/dependency-review-action | v5.0.1 | `bbc44d14a204704ccc493733616cd1e93a0321ec` |
| gitleaks/gitleaks-action | v3.0.0 | `e0c47f4f8be36e29cdc102c57e68cb5cbf0e8d1e` |

> runner 映像（`ubuntu-latest`、`macos-15`）內的 Xcode、Android SDK 等版本由 GitHub 決定；CI 第一次成功執行後要把實際版本補進本表。

## 尚未驗證

- 實機安裝與執行（iOS 需簽章；Android 未接實機）。
- iOS 模擬器與 Android 模擬器上的手動操作。
- CI 上的建置與測試：截至 2026-12-25，所有 workflow 的 job 都沒有啟動，GitHub 回報 “The job was not started because recent account payments have failed or your spending limit needs to be increased”。帳務恢復並跑過一次後再補上 CI 實際版本與結果。

## AI spike（`spike/pose_landmarker/`，issue #10）

獨立 Flutter 專案，使用同一個 Flutter 3.47.6（`spike/pose_landmarker/.fvmrc`），不影響 `mobile/`。

| 項目 | 版本 | 備註 |
|---|---|---|
| `mediapipe_vision` | 0.7.0 | Google 官方套件，釘選 MediaPipe runtime 1.4.0 |
| `camera` | 0.12.2 | |
| Android minSdk | 28 | `mediapipe_vision` 要求；`mobile/` 自 issue #31 起同為 28 |
| iOS 最低版本 | 15.0 | |

實測結果（2026-12-25，本機，在 `spike/pose_landmarker/` 執行，模型先以 `tool/download_models.sh full heavy` 準備）：

| 指令 | 結果 |
|---|---|
| `fvm flutter analyze` | No issues found |
| `fvm flutter test` | 32 個測試全部通過 |
| `fvm flutter build apk --debug` | 成功 |
| `fvm flutter build apk --release` | 成功（151.7MB，含三種 ABI 與 lite／full／heavy 三個模型）；權限只有 `CAMERA` |
| `fvm flutter build ios --no-codesign --debug` | 成功 |
| `fvm flutter build ios --no-codesign --release` | 成功（86.8MB，含三個模型） |

## 即時姿勢教練（MediaPipe，issue #31）

正式 App 以 `MediaPipePoseEstimator`（`mobile/lib/core/pose/`）實作 `PoseEstimator`：
相機 image stream → 裝置上的 MediaPipe Pose Landmarker（lite 模型、CPU、單人、live stream）→
拍攝畫面上的即時骨架。`PoseEstimator` 介面沒有改變。

### 模型檔

| 項目 | 內容 |
|---|---|
| 模型 | Pose Landmarker lite（`mediapipe_vision` 的 `VisionModels.poseLandmarker`），約 5.8 MB |
| 授權 | Apache-2.0（模型卡 https://huggingface.co/litert-community/MediaPipe-PoseLandmarker-Lite ）；App「我的 → AI 與授權說明 → 開放原始碼授權」收錄模型授權、MediaPipe `NOTICE` 與 OpenCV carotene notices |
| 取得方式 | 不進版控。建置前在 `mobile/` 執行 `tool/fetch_pose_model.sh`（即 `dart run mediapipe_core:bundle_models`），依套件釘選的 HuggingFace revision 下載並以 SHA-256 驗證，寫入 `assets/mediapipe/`；`--check` 只檢查。CI 的 build-android、build-ios 在建置前執行 |
| 沒有模型時 | 建置照常成功，App 照常可拍照；拍攝畫面顯示「即時教練暫停」 |
| 授權檔更新 | 升級 `mediapipe_vision` 後執行 `tool/update_third_party_notices.sh` 並提交 `assets/licenses/` |

### 支援與降級

門檻沿用 [AI_SPIKE_REPORT.md](AI_SPIKE_REPORT.md) §4.3，**都是待實機驗證的假設**。App 依「每秒處理完的畫面數」自動判斷，
不維護裝置清單：

| 等級 | 條件 | App 目前的行為 |
|---|---|---|
| 無法安裝 | Android 8 以下（API < 28）、iOS 14 以下 | 商店不提供安裝 |
| C：不支援即時 AI | 模型不存在或載入失敗、MediaPipe 在這台裝置建立失敗、相機不提供 image stream、執行中出錯；或暖機 3 秒後連續 5 秒平均低於 **8 FPS** | 停止辨識，拍攝畫面左上顯示「即時教練暫停」與原因；預覽、計時器、快門照常。該次進入拍攝畫面不再重試，下次進入再試 |
| B：降級模式 | 8–15 FPS | 目前照常畫骨架（尚無自動快門與即時修正提示可放慢）；等相關 issue 實作時依此級距調整 |
| A：完整即時教練 | ≥ 15 FPS | 即時骨架 |
| 使用者關閉 | 「我的 → 即時姿勢教練」關閉 | 不載入 MediaPipe，拍攝畫面顯示「即時教練已關閉」 |

其他限制：

- Android 轉換：YUV→RGBA 在 Dart 主 isolate 執行，長邊超過 640 px 時以整數倍降取樣（`ResolutionPreset.veryHigh` 的 1920×1080 會取 1/3）。
- 疊圖以 image stream 的長寬比做 cover 對齊；預覽與 image stream 長寬比不同的 Android 裝置，骨架可能略有偏移。
- 只取第一個人，只用 2D 座標。前鏡頭在 Android 預覽是鏡像，座標跟著鏡像。
- 「是不是人」的過濾（#114）：模型回傳的骨架要雙肩、雙髖信心值 ≥ 0.6、骨架外框長邊 ≥ 畫面 1/4、連續 3 個畫面都通過才當成偵測到人，否則當成沒有人（不畫骨架、不出提示、不自動倒數）。門檻集中在 `mobile/lib/core/pose/pose_detection_thresholds.dart`，理由與待實機確認事項見 [AI_SPIKE_REPORT.md](AI_SPIKE_REPORT.md) §4.5。
- 一個相機同時提供預覽、拍照與 image stream；個別 Android 裝置能否同時綁定三種用途未實測。

### 實測結果（2026-12-25，本機，`mobile/`，模型已用 `tool/fetch_pose_model.sh` 準備）

| 指令 | 結果 |
|---|---|
| `fvm dart format --set-exit-if-changed .` | 0 changed |
| `fvm flutter analyze --fatal-infos --fatal-warnings` | No issues found |
| `fvm flutter test` | 108 個測試全部通過（adapter 以假模型輸出測試） |
| `fvm flutter build apk --debug` | 成功 |
| `fvm flutter build apk --release` | 成功（122.0MB，含三種 ABI 的 MediaPipe 原生庫與 lite 模型）；`aapt2` 確認 `minSdkVersion 28`，權限為 `CAMERA`、`ACCESS_NETWORK_STATE`（沒有 `INTERNET`） |
| `fvm flutter build ios --simulator --debug` | 成功（只建 arm64） |
| `fvm flutter build ios --no-codesign --debug` | 成功 |

未驗證（待 owner 實機）：iOS 與 Android 實機上骨架是否跟著人移動、是否達 15 FPS、降級門檻是否合理、拍照與 image stream 同時進行是否穩定。

