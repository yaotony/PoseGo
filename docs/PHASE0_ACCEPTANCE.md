# Phase 0 驗收報告

| 項目 | 內容 |
|---|---|
| issue | #12（父票 #1） |
| 驗收日期 | 2026-12-25 |
| 對照版本 | 初次驗收：`main` @ `b5a2652`（#3～#11 與 #2 全部合併後）；mobile 複驗：`main` @ `6853c77`（PR #24 合併後） |
| 驗收方式 | 模擬新開發者：`git clone https://github.com/yaotony/PoseGo.git` 到暫存目錄，所有指令都在這份乾淨 clone 執行 |
| 驗收環境 | macOS 26.6.2（Apple Silicon）、Docker Compose v5.7.1、uv（Homebrew）、FVM＋Flutter 3.47.6、Xcode 26.4、gitleaks 8.30.1 |
| Exit criteria 來源 | [PHASE0_PLAN.md](PHASE0_PLAN.md)「Exit criteria」 |

## 結論

7 條 exit criteria：**3 條通過、1 條未通過、3 條待 owner**。

- **初次驗收發現的阻擋性問題已修正**：`mobile/pubspec.yaml` 引用的 4 張示範照（`mobile/assets/poses/*.jpg` 與 `3.0x/`）
  原本被 `.gitignore` 擋掉沒進版控，乾淨 clone 的 `flutter analyze`、`flutter test`、`build apk`、`build ios` 全部失敗（§2.3）。
  PR #24（`6853c77`）在 `.gitignore` 加了 `!mobile/assets/**` 並補回 8 張圖；重新乾淨 clone 複驗，mobile CI 那組指令全部通過（§2.4）。
- **CI 從未實際執行**（帳務問題），criteria 2 因此仍未通過；criteria 5 本機兩平台都已建置成功，但要等 CI 實際跑過才算數，列為待 owner。
- spike 報告沒有實測數據，等 owner 實機量測（#10 仍為 ready-for-human）。

## 1. Exit criteria 逐條結果

| # | Exit criteria | 狀態 | 證據（指令與關鍵輸出） |
|---|---|---|---|
| 1 | 新開發者照文件啟動後端與依賴 | **通過**（附註：主機埠衝突時需自行改埠） | 見 §2.1。`cp .env.example .env` → `docker compose up --build -d`；三個容器 healthy；`/health` 200、`/ready` 200、`/api/v1/meta` 200；停掉 redis／postgres 時 `/ready` 回 503 與錯誤封包；`python -m app.seed` 兩次筆數相同 |
| 2 | CI 在乾淨 PR 全綠 | **未通過** | 見 §2.2。目前全部 16 個 run 都是 `failure`，每個 job 都是 “The job was not started because recent account payments have failed or your spending limit needs to be increased”。本機替代驗證：後端 5 個 job 的指令全綠；mobile 初次驗收因缺示範照失敗，PR #24 修正後複驗全綠（§2.4）。CI 本身仍未執行 |
| 3 | Migration 套用到空資料庫 | **通過** | `uv run pytest -q -rs` 29 passed、無 SKIPPED；`tests/test_migrations.py` 6 項（含 `test_upgrade_and_downgrade_on_empty_database`）以 testcontainers `postgres:17` 執行並 PASSED。compose 啟動 log：`Running upgrade  -> 0001, 初始 schema…`，`alembic_version` = `0001`，建出 19 張資料表 |
| 4 | API 合約驗證通過 | **通過** | `make openapi`：Redocly `Woohoo! Your API description is valid.`；`check_openapi.py`：`OpenAPI 合約與程式一致。`，exit 0 |
| 5 | Flutter 兩平台在 CI build 成功（簽章可延後） | **待 owner**（本機通過，CI 未執行） | CI 未執行（帳務）。初次驗收（`b5a2652`）本機乾淨 clone 的 apk 與 ios build 都失敗：`No file or variants found for asset: assets/poses/beach-look-back.jpg.`（§2.3）。PR #24 後重新乾淨 clone（`6853c77`）：`flutter build apk --debug` → `✓ Built build/app/outputs/flutter-apk/app-debug.apk`；`flutter build ios --no-codesign --debug` → `✓ Built build/ios/iphoneos/Runner.app`（§2.4） |
| 6 | AI spike 報告有實測數據與支援裝置建議 | **待 owner** | `docs/AI_SPIKE_REPORT.md` 狀態為「草稿……實機數據待 owner 填入」，所有數據欄位為「待 owner 實機填入」；4.3 的裝置門檻標明「沒有實測依據」。spike 程式在乾淨 clone `analyze` 無問題、`test` 32 passed。#10 為 OPEN、`ready-for-human` |
| 7 | 沒有 commit 任何 secret | **通過** | `gitleaks git --redact -v .`：`12 commits scanned … no leaks found`；以 AWS／Google API key／GitHub token／`sk-`／私鑰／Slack token pattern grep 全部歷史無結果；歷史中沒有 `.env`、`*.pem`、`*.p12`、`*.jks`、`*.keystore`、`*.key`、`google-services.json` 等檔案；版控中只有 `.env.example`（內含明示的開發用密碼 `posego_dev_password`） |

PHASE0_PLAN 另外要求的項目（不在 exit criteria 內，但 #1／#12 有提到）：

| 項目 | 狀態 | 證據 |
|---|---|---|
| `main` 分支保護 | **未設定（待 owner）** | `gh api repos/yaotony/PoseGo/branches/main/protection` → `{"message":"Branch not protected", … "status":"404"}` |
| 子票狀態 | 符合預期 | #2～#9、#11 為 CLOSED；#10 為 OPEN，標籤 `ready-for-human, model:opus`（PR #22 已合併 spike 程式與報告範本，量測待 owner）；#12 為 OPEN |

## 2. 驗證紀錄

### 2.1 照 README 啟動（criteria 1、3）

主機的 5432、6379、8000 已被本機其他專案（quantdinger-db、quantdinger-redis、jbplatform-api）占用，
所以加了一個 compose override 檔改主機埠（只改主機端，容器內部不變）：

```yaml
services:
  postgres:
    ports: !override
      - "15432:5432"
  redis:
    ports: !override
      - "16379:6379"
  api:
    ports: !override
      - "18000:8000"
```

compose 的 `ports` 在 override 檔中預設是合併而不是取代，必須用 `!override`。README 目前沒有說明埠衝突的處理方式。

```text
$ cp .env.example .env
$ COMPOSE_FILE=docker-compose.yml:<override> docker compose up --build -d
 Container posego-postgres Healthy / posego-redis Healthy / posego-api Started
$ docker compose ps
posego-api        Up (healthy)   0.0.0.0:18000->8000/tcp
posego-postgres   Up (healthy)   0.0.0.0:15432->5432/tcp
posego-redis      Up (healthy)   0.0.0.0:16379->6379/tcp
$ docker compose logs api
docker-entrypoint: alembic upgrade head
INFO  [alembic.runtime.migration] Running upgrade  -> 0001, 初始 schema：由 database/001_initial_schema.sql 手寫轉換。
INFO:     Uvicorn running on http://0.0.0.0:8000
{"timestamp": "...", "level": "INFO", "logger": "posego.access", "message": "request", "request_id": "1470659b-…", "method": "GET", "path": "/health", "status": 200, "duration_ms": 28.26}
```

| 請求 | 結果 |
|---|---|
| `GET /health` | `200`，`{"status":"ok","service":"posego-api"}`，有 `x-request-id` |
| `GET /ready` | `200`，`{"status":"ready","environment":"local"}` |
| `GET /api/v1/meta` | `200`，`{"product":"PoseGo","api_version":"v1"}` |
| `docker compose stop redis` 後 `GET /ready` | `503`，`{"error":{"code":"not_ready","message":"Redis 無法連線或 ping 失敗。","request_id":"…"}}` |
| `docker compose stop postgres` 後 `GET /ready` | `503`，`{"error":{"code":"not_ready","message":"PostgreSQL 無法連線或查詢失敗。","request_id":"…"}}` |
| 兩者重新啟動後 `GET /ready` | `200` |
| `GET /nope` | `404`，`{"error":{"code":"not_found","message":"Not Found","request_id":"…"}}` |
| 帶 `X-Request-ID: accept-test-1` 呼叫 `/health` | 回應標頭 `x-request-id: accept-test-1` |
| `docker compose exec api id` | `uid=100(app) gid=101(app)`（非 root） |

Seed（`docker compose exec -T api python -m app.seed`）：

| 資料表 | seed 前 | 第 1 次後 | 第 2 次後 |
|---|---|---|---|
| scenes | 0 | 8 | 8 |
| styles | 0 | 6 | 6 |
| pose_categories | 0 | 4 | 4 |
| poses | 0 | 4 | 4 |

seed 指令兩次都輸出 `styles: 6`、`poses: 4`、`pose_assets: 4`、`pose_scene_mapping: 10`、`pose_style_mapping: 8`。

最後執行 `docker compose down -v`，容器、網路與兩個資料卷都已移除。

### 2.2 CI（criteria 2）

```text
$ gh run list --limit 10
completed failure  feat(spike): … (#22)            Security   main      push          51735310342
completed failure  AI 可行性 spike …               Security   issue-10  pull_request  51735179712
completed failure  feat(mobile): … (#21)           mobile-ci  main      push          51734361900
…（10 筆全部 failure）
$ gh run list --limit 100 --json conclusion → [{"c":"failure","n":16}]   # 目前全部 16 個 run 都失敗
$ gh run view 51730517448    # Backend CI
X OpenAPI lint 與比對 / Docker image build / lint 與型別檢查 / pytest（PostgreSQL 與 Redis） / requirements.txt 與 uv.lock 一致
X The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings
```

`mobile-ci`（51734361900）與 `Security`（51735310342）的 job 也是同一則訊息。沒有任何 job 實際執行過。

本機替代驗證（乾淨 clone，指令與 workflow 相同；以下 mobile 結果為初次驗收 `b5a2652`，修正後的複驗見 §2.4）：

| Workflow／job | 指令 | 結果 |
|---|---|---|
| backend `quality` | `uv sync --locked`、`uv run ruff check .`、`uv run ruff format --check .`、`uv run mypy app scripts` | 全部 exit 0（`All checks passed!`、`23 files already formatted`、`Success: no issues found in 17 source files`） |
| backend `test` | `uv run pytest -q -rs` | `29 passed, 1 warning`，輸出無 `SKIPPED`（PostgreSQL 由 testcontainers 自動起，未設 `TEST_DATABASE_URL`） |
| backend `openapi` | `make openapi` | 通過（見 criteria 4） |
| backend `docker` | `docker build --tag posego-api:acceptance backend/` | exit 0 |
| backend `requirements-sync` | 與 workflow 相同的 `uv export --locked … ` ＋ 去檔頭 diff | 一致 |
| mobile `analyze-test` | `fvm install`、`fvm flutter pub get`、`fvm dart format --output=none --set-exit-if-changed .` | 通過（`Formatted 43 files (0 changed)`） |
| | `fvm flutter analyze --fatal-infos --fatal-warnings` | **失敗**：4 個 `asset_does_not_exist` warning（`assets/poses/{beach-look-back,wall-arms-up,street-walk-turn,cafe-hair-tuck}.jpg`），exit 1 |
| | `fvm flutter test` | **失敗**：`No file or variants found for asset: assets/poses/beach-look-back.jpg.` / `Failed to build asset bundle` |
| mobile `build-android` | `fvm flutter build apk --debug` | **失敗**：`Target debug_android_application failed: Exception: Failed to bundle asset files.` |
| mobile `build-ios` | `fvm flutter build ios --no-codesign --debug` | **失敗**：`Failed to package …/mobile.`、`Command PhaseScriptExecution failed` |
| spike | `fvm flutter pub get`、`fvm flutter analyze`、`fvm flutter test`（`spike/pose_landmarker/`） | 通過（`No issues found!`、`32` 個測試全部通過） |
| Security `secret-scan` | `gitleaks git --redact -v .` | `no leaks found` |
| Security `dependency-review` | — | 只在 GitHub PR 上執行，無法本機重現 |

### 2.3 缺少示範照的根因與確認（criteria 2、5）

```text
$ git check-ignore -v mobile/assets/poses/beach-look-back.jpg
.gitignore:19:*.jpg	mobile/assets/poses/beach-look-back.jpg
$ git ls-files mobile/assets/poses
mobile/assets/poses/README.md
```

- `.gitignore` 第 19 行 `*.jpg` 忽略所有 jpg；例外 `!assets/**` 中間有斜線，依 gitignore 規則只相對於 repo 根目錄，
  因此不會放行 `mobile/assets/`。
- `mobile/pubspec.yaml` 第 29～32 行宣告了這 4 張圖；`mobile/assets/poses/README.md` 說明它們來自根目錄
  `assets/poses/thumb/*.jpg`（240×360）與 `assets/poses/*.png`（832×1248，實為 JPEG，放在 `3.0x/`）。
- 本機原開發 worktree 已清除，找不到原檔；根目錄來源檔都在版控中。

確認方式（只在暫存 clone 內，未 commit）：依 README 複製 `assets/poses/thumb/<name>.jpg` → `mobile/assets/poses/<name>.jpg`、
`assets/poses/<name>.png` → `mobile/assets/poses/3.0x/<name>.jpg` 後重跑：

| 指令 | 結果 |
|---|---|
| `fvm flutter analyze --fatal-infos --fatal-warnings` | `No issues found!` |
| `fvm flutter test` | `+27: All tests passed!` |
| `fvm flutter build apk --debug` | `✓ Built build/app/outputs/flutter-apk/app-debug.apk` |
| `fvm flutter build ios --no-codesign --debug` | `✓ Built build/ios/iphoneos/Runner.app` |

修正方向：在 `.gitignore` 加上 `!mobile/assets/**`（或 `!**/assets/**`），把 8 個圖檔 commit 進去；
並讓 CI 真的跑一次 `mobile-ci` 確認。已由 PR #24 修正，複驗見 §2.4。

### 2.4 PR #24 後的 mobile 複驗（criteria 2 mobile 部分、criteria 5）

重新 `git clone https://github.com/yaotony/PoseGo.git` 到暫存目錄（`main` @ `6853c77`），`git ls-files mobile/assets/poses`
列出 README 與 8 張圖（4 張縮圖、4 張 `3.0x/`）。在 `mobile/` 執行與 `mobile-ci.yml` 相同的指令：

| 指令 | 結果 |
|---|---|
| `fvm install` | `Project now uses Flutter SDK : SDK Version : 3.47.6` |
| `fvm flutter pub get` | exit 0 |
| `fvm dart format --output=none --set-exit-if-changed .` | `Formatted 43 files (0 changed)`，exit 0 |
| `fvm flutter analyze --fatal-infos --fatal-warnings` | `No issues found!`，exit 0 |
| `fvm flutter test` | `+27: All tests passed!`，exit 0 |
| `fvm flutter build apk --debug` | `✓ Built build/app/outputs/flutter-apk/app-debug.apk`，exit 0 |
| `fvm flutter build ios --no-codesign --debug` | `✓ Built build/ios/iphoneos/Runner.app`，exit 0 |

## 3. 未完成項

| # | 項目 | 負責人 |
|---|---|---|
| 1 | 恢復 GitHub Actions 帳務，讓 Backend CI、mobile-ci、Security 在一個乾淨 PR 上實際跑完並全綠 | Owner |
| 2 | CI 首次成功後，把 runner 實際版本（Python patch、Xcode、Android SDK）補進 `docs/BUILD_MATRIX.md` | 平台／DevOps |
| 3 | `main` 開啟分支保護（必須 PR、必要 status check、禁止 force push） | Owner |
| 4 | AI spike 實機量測：至少 iOS 1 台＋Android 1 台，填 `docs/AI_SPIKE_REPORT.md` 第 1 節並依結果確認 4.3 的裝置門檻（#10） | Owner |
| 5 | 依實測結果寫出支援裝置建議（A／B／C 等級的實際門檻） | Owner、Mobile 工程 |
| 6 | README 補充主機埠衝突時的 compose override 做法（`ports: !override`） | 後端工程 |

## 4. 外部帳號／金鑰需求

| # | 需求 | 用途 | 負責人 |
|---|---|---|---|
| 1 | GitHub 帳務（付款方式或 spending limit） | 讓 Actions job 能啟動；macOS runner（`build-ios`）計費較高 | Owner |
| 2 | Apple Developer Program 帳號與簽章憑證 | iOS 實機安裝（spike 量測需要）、TestFlight 與上架 | Owner |
| 3 | Android 上架簽章 keystore 與 Google Play Console 帳號 | release APK／AAB 正式簽章（目前 release 用 debug 簽章） | Owner |
| 4 | 部署平台與 secret manager（THREAT_MODEL Q7） | 外部測試環境、TLS、資料庫與 Redis 憑證 | Owner、平台／DevOps |
| 5 | 雲端 AI 供應商帳號與 DPA（Q5） | 場景分析與照片評論；需先完成供應商盡職調查 | Owner、法務 |
| 6 | 物件儲存（S3 相容）帳號 | 可選上傳流程 | 平台／DevOps |
| 7 | OIDC／身分提供者 | Phase 1 登入 | 後端工程、Owner |
| 8 | 示範照的原創或合法授權來源 | 目前 4 張為 AI 合成，上架前必須替換 | 內容營運、Owner |

## 5. 已知風險

| # | 風險 | 來源 | 負責人 |
|---|---|---|---|
| 1 | CI 從未執行，secret scanning、dependency review、測試等「已設定」的控制實際上都沒有在擋 PR；本次驗收就發現一個 CI 本來會抓到的缺檔問題（已由 PR #24 修正） | THREAT_MODEL §0、Q9 | Owner |
| 2 | `main` 無分支保護，可直接 push 或 force push | THREAT_MODEL §0.1 #1 | Owner |
| 3 | 身分驗證、授權（IDOR）尚未實作，Phase 1 第一個使用者資源端點前必須完成 | THREAT_MODEL §0.1 #2 | 後端工程 |
| 4 | 無速率限制與上傳／AI 配額，Redis 故障時需 fail-closed | THREAT_MODEL §0.1 #3 | 後端工程 |
| 5 | 同意資料模型需修正，且缺伺服器端同意檢查 | THREAT_MODEL §0.1 #5、Q1、Q2 | 後端工程、法務 |
| 6 | 照片與評論保存期限、刪除流程未定 | THREAT_MODEL §0.1 #6、Q3、Q4 | Owner、後端工程 |
| 7 | 雲端 AI 供應商與處理區域未定，資料是否可離開台灣未決 | THREAT_MODEL §0.1 #8、Q5、Q6 | Owner、法務 |
| 8 | 隱私權政策、同意文字尚未依個資法與目標市場審閱 | THREAT_MODEL §0.1 #11、Q6 | 法務、Owner |
| 9 | 事件回應負責人、隱私負責人未指派 | THREAT_MODEL §0.1 #12、Q8 | Owner |
| 10 | MediaPipe runtime 會把使用量 metrics 傳給 Google 且無法關閉，需告知同意並在 App Privacy 申報，或改用其他方案 | AI_SPIKE_REPORT 3.3、4.4-1 | Owner、隱私負責人 |
| 11 | `mediapipe_vision` 要求 Android API 28，`mobile/` 目前 minSdk 24，導入時會排除 Android 7–8 | AI_SPIKE_REPORT 3.4、4.4-2；BUILD_MATRIX | Owner |
| 12 | `mediapipe_vision` 為 0.x、首發不到兩個月，API 可能變動；是否保留原生 SDK 備案 | AI_SPIKE_REPORT 3.5、4.4-5 | Owner |
| 13 | 模型選擇（lite／full／heavy）影響 app 大小與裝置門檻；spike release APK 151.7 MB | AI_SPIKE_REPORT 3.4、4.4-4 | Owner、Mobile 工程 |
| 14 | spike 的 15 FPS／500 ms／90％／0.7 門檻沒有實測依據 | AI_SPIKE_REPORT 4.3 | Owner |
| 15 | mediapipe_vision 第一次建置要從 `storage.googleapis.com` 下載原生庫，CI 需能連外 | AI_SPIKE_REPORT 3.4 | 平台／DevOps |
| 16 | 實機安裝、iOS／Android 模擬器手動操作都未驗證 | BUILD_MATRIX「尚未驗證」 | Mobile 工程 |
| 17 | 容器映像用浮動 tag（`postgres:17`、`redis:7.4`、`python:3.12-slim`），CI 與其他機器拉到的 patch 版本可能不同；上線前要改 digest | BUILD_MATRIX、TECHNICAL_DECISIONS §6 | 平台／DevOps |
| 18 | compose 把 PostgreSQL、Redis 綁在主機所有介面（`5432:5432`、`6379:6379`），搭配公開的開發密碼，在共用網路上會被連到；且固定 `container_name` 讓同一台機器無法同時跑兩份 | 本次驗收觀察 | 後端工程 |
| 19 | `.gitignore` 以副檔名排除照片，例外規則寫法容易漏掉子目錄（本次缺檔的根因；`mobile/assets` 已由 PR #24 補例外，之後新增的資產目錄仍要注意） | 本次驗收觀察 | Mobile 工程 |

## 6. 建議的 Phase 1 票（只列標題，未開票）

| # | 標題 | 一句話 |
|---|---|---|
| 1 | 恢復 CI 並開啟 `main` 分支保護 | Owner 處理帳務後確認三個 workflow 在乾淨 PR 全綠，設定必要 status check。 |
| 2 | AI spike 實機量測與支援裝置矩陣 | 依 AI_SPIKE_PROTOCOL 實測並填報告，定出 A／B／C 裝置等級門檻。 |
| 3 | OIDC／JWT 身分驗證與預設拒絕 | 加入登入與使用者身分，所有使用者資源以目前使用者過濾。 |
| 4 | 姿勢圖鑑 API（列表、篩選、詳情） | 實作合約中姿勢相關端點，讀取 seed 的 scenes／styles／poses。 |
| 5 | App 姿勢圖鑑與詳情畫面接 API | 把首頁與圖鑑的假資料換成後端資料，含載入與錯誤狀態。 |
| 6 | 相機服務實作（camera 套件）與權限流程 | 以實際 camera 套件實作 `CameraService`，完成相機生命週期與權限說明。 |
| 7 | MediaPipe 正式導入 `PoseEstimator`（含 minSdk 28） | 依 spike 結論接入 `mediapipe_vision`，處理 metrics 告知與 Android minSdk。 |
| 8 | 姿勢比對與即時教練提示 MVP | 以正規化關節角度為主的比對，產生修正提示，文案不評斷外貌。 |
| 9 | 收藏與拍攝 session API | 實作 favorites 與 sessions 端點，含授權檢查。 |
| 10 | 速率限制與配額 | 以 Redis 實作 API 速率限制，Redis 故障時敏感功能 fail-closed。 |
| 11 | 同意資料模型修正與同意 API | 依 THREAT_MODEL §6 修正 `consent_records` 並實作同意紀錄與撤回。 |
| 12 | 帳號刪除與資料保存期限流程 | 依 owner 決定的保存期限實作刪帳號與相關資料清除。 |
| 13 | compose 本機開發強化 | 埠改由 `.env` 設定、預設只綁 127.0.0.1、移除固定 container_name，README 補說明。 |
| 14 | 容器映像與 Python 依賴固定（digest、hash） | 依 TECHNICAL_DECISIONS §6 以 digest 固定映像、requirements 加 hash。 |
