# PoseGo — Engineering Starter Pack

PoseGo is a cross-platform AI photo-pose coach. This repository starter captures the confirmed decisions:
- Product: **姿拍 PoseGo**（中文：姿拍；英文：PoseGo）
- Platforms: **iOS + Android**
- Primary capture mode: **tripod / self-timer**
- Pose content: **hybrid** (licensed/original human demonstrations + AI-generated skeletal/diagram assets)
- AI: **hybrid** (on-device pose estimation first; cloud AI for scene understanding, recommendations and optional photo critique)

> This is a Phase 0 starter, not a production-ready application. Secrets, Apple/Google signing, billing provider setup, production object storage, legal review, and real model evaluation remain deployment tasks.

## Repository layout

```text
posego/
├── AGENTS.md
├── README.md
├── PRODUCT.md
├── PHASE0_AGENT_PROMPT.md
├── .env.example
├── .gitignore
├── docker-compose.yml
├── .github/
│   ├── CODEOWNERS
│   ├── PULL_REQUEST_TEMPLATE.md
│   └── ISSUE_TEMPLATE/
│       ├── bug.md
│       ├── feature.md
│       └── config.yml
├── assets/                     # 姿勢示範圖
├── docs/
│   ├── PRODUCT_SPEC.md
│   ├── TECHNICAL_DECISIONS.md
│   ├── DATA_PRIVACY_SECURITY.md
│   ├── THREAT_MODEL.md         # 威脅模型、相機／媒體資料流圖、控制對照表
│   ├── BUILD_MATRIX.md         # 實測工具與套件版本
│   ├── TEST_REPORT.md          # 測試報告與功能說明（含截圖，截圖在 docs/screenshots/）
│   ├── PHASE0_PLAN.md
│   ├── API_CONVENTIONS.md
│   ├── CONTRIBUTING.md         # Conventional Commits 與 SemVer
│   └── agents/
├── database/
│   └── 001_initial_schema.sql  # 僅供參考；schema 正本是 Alembic migration
├── Makefile                    # openapi-lint、openapi-check
├── redocly.yaml                # OpenAPI lint 設定
├── openapi/
│   ├── openapi.yaml
│   └── README.md
├── mobile/                     # Flutter App（姿拍 PoseGo），見 mobile/README.md
└── backend/
    ├── Dockerfile
    ├── pyproject.toml          # uv 專案設定（依賴與 ruff/mypy/pytest 設定）
    ├── uv.lock
    ├── requirements.txt        # 由 uv.lock 匯出，供 Dockerfile 使用
    ├── alembic.ini
    ├── docker-entrypoint.sh    # 容器啟動前執行 alembic upgrade head
    ├── migrations/             # Alembic migration（schema 正本）
    ├── app/                    # pose_catalog（圖鑑查詢）、data/poses.json（32 式 seed 資料）、settings、auth（OIDC／JWT、預設拒絕）、openapi_security、logging_config、middleware、errors、checks、consents、account、retention、routers/、db/、seed.py
    ├── scripts/                # check_openapi.py（合約與程式比對）、dev_auth.py（本機開發用 JWT 金鑰與 token）
    └── tests/
```

## CI

CI 在 `.github/workflows/`，所有 action 都以完整 commit SHA pin（後面註解版本號），不使用任何正式環境 secret。

### 後端：`backend-ci.yml`

pull request 與 push 到 main；只在 `backend/`、`openapi/`、`Makefile`、`redocly.yaml` 或此 workflow 有變動時觸發。

| Job | 內容 |
| --- | --- |
| `quality` | Python 3.12、`uv sync --locked`、`ruff check`、`ruff format --check`、`mypy app scripts` |
| `test` | 以 service container 啟動 `postgres:17` 與 `redis:7.4`，設 `TEST_DATABASE_URL` 後跑 `pytest -q -rs`（含 migration 與 seed 測試）；輸出出現任何 `SKIPPED` 即失敗，確保 PostgreSQL 測試不會被默默略過 |
| `openapi` | Node 20，`make openapi-lint` 與 `make openapi-check` |
| `docker` | `docker build backend/`，只建置不推送 |
| `requirements-sync` | `uv export --no-dev --no-hashes --no-emit-project` 的結果必須與 `backend/requirements.txt` 一致；不一致時依訊息重新匯出 |

`security.yml`（所有 pull request 與 push 到 main，不受路徑限制）：

- `dependency-review`：`actions/dependency-review-action` 檢查 PR 帶入的依賴變更（僅 pull request）。
- `secret-scan`：gitleaks 掃描完整 git 歷史。

### Mobile：`mobile-ci.yml`

pull request 與 push 到 main；只在 `mobile/` 或此 workflow 有變動時觸發。Flutter 版本須與 `mobile/.fvmrc` 一致（每個 job 會檢查）。

| Job | 內容 |
| --- | --- |
| `analyze-test` | `dart format --set-exit-if-changed`、`flutter analyze --fatal-infos --fatal-warnings`、`flutter test` |
| `build-android` | Temurin 17、`flutter build apk --debug`，上傳 debug APK artifact |
| `build-ios` | macos-15、`flutter build ios --no-codesign --debug` |

細節見 `mobile/README.md` 的 CI 段落。

本機重現請見下方「Local development」的品質檢查指令。

## Local development

1. 複製環境變數範本：`cp .env.example .env`。範本中的 `POSTGRES_PASSWORD` 只供本機開發，不得用於正式環境；`.env` 已被 `.gitignore` 排除，請勿 commit。
2. 啟動資料庫、Redis 與 API：

   ```bash
   docker compose up --build
   ```

   api 容器啟動時會先執行 `alembic upgrade head`（`backend/docker-entrypoint.sh`），migration 成功才啟動 API；失敗時容器直接結束，可用 `docker compose logs api` 查看原因。PostgreSQL 不再透過 initdb 套用 `database/001_initial_schema.sql`。

   寫入參考資料（場景、風格、姿勢分類）與 4 個示範姿勢（可重複執行，以 slug upsert，筆數不變；內容全為合成資料，資產 URL 為 `placeholder://` 佔位）：

   ```bash
   docker compose exec api python -m app.seed
   ```

   > 從舊版升級：若本機的 `posego-postgres-data` 資料卷是先前由 initdb 套用 SQL 建立的，資料表已存在但沒有 `alembic_version`，api 會因 migration 失敗而無法啟動。開發資料可丟棄時執行 `docker compose down -v` 重建；要保留資料時，先確認 schema 與 migration 0001 相同，再執行 `docker compose run --rm api alembic stamp 0001` 標記版本。

   不經 compose、直接在本機跑 API（需自備 PostgreSQL 與 Redis，並設定 `DATABASE_URL`、`REDIS_URL`，缺少時啟動即失敗）：

   ```bash
   cd backend
   uv sync
   set -a; source ../.env; set +a
   uv run alembic upgrade head      # 建立或升級 schema
   uv run python -m app.seed        # 參考資料與示範姿勢（可重複執行）
   uv run uvicorn app.main:app --reload
   ```

   資料庫 schema 由 Alembic 管理（`backend/migrations/`），連線字串讀 `DATABASE_URL`。新增 migration：`uv run alembic revision -m "說明"`，內容手寫並同步更新 `app/db/models.py`；退回：`uv run alembic downgrade -1`。`APP_ENV=production` 時 seed 預設拒絕執行，需加 `--allow-production`。

   資料保存期限：排程每天執行 `uv run python -m app.retention`（容器內為 `python -m app.retention`；`--dry-run` 只計數），刪除超過 `DATA_RETENTION_DAYS`（預設 365 天，暫定）的拍攝 session。規則見 [docs/DATA_PRIVACY_SECURITY.md](docs/DATA_PRIVACY_SECURITY.md)「資料保存期限」。

   品質檢查（與 CI 的 `quality`、`test` job 相同）：

   ```bash
   cd backend && uv run ruff check . && uv run ruff format --check . && uv run mypy app scripts && uv run pytest -q -rs
   ```

   OpenAPI 合約檢查（在 repo 根目錄）：`make openapi-lint` 與 `make openapi-check`，說明見 [openapi/README.md](openapi/README.md)。

   API 測試以假依賴取代資料庫。`tests/test_migrations.py`（upgrade／downgrade、schema 與原 SQL 比對、ORM 與 migration 一致、seed 重跑）需要 PostgreSQL：預設用 testcontainers 自動起 `postgres:17`（需要 Docker，使用隨機埠）；也可設定 `TEST_DATABASE_URL`（`postgresql+psycopg://`，帳號需有 CREATE DATABASE 權限）指向自備的伺服器。兩者都沒有時這些測試會 skip（本機可以，CI 不允許，見上方 CI 段落）。

   更新依賴後請重新匯出 Docker 用的 requirements：`uv export --no-dev --no-emit-project -o requirements.txt`（含 hash，Dockerfile 以 `pip install --require-hashes` 安裝）。

   身分驗證（OIDC／JWT）：除 `/health`、`/ready`、`/api/v1/meta`、`/api/v1/poses`、`/api/v1/poses/{poseId}`（公開的圖鑑內容）外，所有端點（含 `/api/v1/recommendations`）都要帶 `Authorization: Bearer <jwt>`，新端點不加 `@public` 就需要登入（`backend/app/auth.py`）。設定是 `.env` 的 `OIDC_ISSUER`、`OIDC_AUDIENCE`、`OIDC_JWKS_URL`（必填），正式環境是 Google，Apple 為選用（見下方「登入」）。本機開發用測試金鑰，金鑰只存在 `backend/.dev-auth/`（不進版控）：

   ```bash
   cd backend
   uv run python -m scripts.dev_auth init                 # 產生 RSA 金鑰與 jwks.json
   set -a; source ../.env; set +a
   uv run python -m scripts.dev_auth token --sub dev-user # 印出 token（iss／aud 取自 .env）
   ```

   compose 會把 `backend/.dev-auth` 唯讀掛進 api 容器，`.env.example` 的 `OIDC_JWKS_URL=file:///app/.dev-auth/jwks.json` 指向它；不經 compose 直接跑時改成 `file://<repo 絕對路徑>/backend/.dev-auth/jwks.json`。`file://`、`http://` 只在 `APP_ENV=local` 允許。測試不需要任何外部帳號：每次執行都在測試內產生 RSA 金鑰，並在 127.0.0.1 隨機埠提供 JWKS。

   **登入（issue #64、#95）**：API 同時接受 Google 與 Apple 的 ID token。`OIDC_ISSUER`／`OIDC_AUDIENCE`／`OIDC_JWKS_URL` 是主要提供者（正式環境填 Google；本機填開發金鑰），另外設定 `OIDC_APPLE_AUDIENCE`（bundle id）就同時接受 Apple。API 依 token 的 `iss` 選提供者，再用該提供者自己的 JWKS 驗簽章；使用者以 (issuer, sub) 識別，同一個人用 Google 與 Apple 登入是兩個帳號。後端不存 email 與姓名。各變數見 `.env.example`。owner 要做的設定：

   - **Google Cloud Console**：
     1. 設定 OAuth 同意畫面。
     2. 建立三個 OAuth client：iOS（填 bundle id）、Android（填 package name 與簽章憑證的 SHA-1）、Web 應用程式。
     3. App 的 `serverClientId` 設成 Web client，ID token 的 `aud` 就會是 Web client ID；後端 `OIDC_AUDIENCE` 填 Web client ID（需要時可用逗號再加 iOS client ID）。`OIDC_ISSUER=https://accounts.google.com,accounts.google.com`、`OIDC_JWKS_URL=https://www.googleapis.com/oauth2/v3/certs`。
   - **Apple Developer**：在 App ID 開啟 Sign in with Apple capability。後端只驗證 identity token，不需要任何 secret；`OIDC_APPLE_AUDIENCE` 填 bundle id。

   本機舊資料：migration 0005 把既有使用者的 `auth_issuer` 一律回填成 `https://accounts.google.com`。本機以開發金鑰建立的使用者因此對不上，下次用 dev token 呼叫會建出新帳號；要沿用舊帳號，在本機資料庫執行（issuer 換成 `.env` 的 `OIDC_ISSUER` 第一個值）：

   ```sql
   UPDATE users SET auth_issuer = 'https://dev-auth.posego.invalid/'
   WHERE auth_issuer = 'https://accounts.google.com';
   ```

   已知限制（尚未處理，見 `docs/THREAT_MODEL.md` §9）：Apple 的 identity token 只有約 10 分鐘效期且 App 無法靜默更新；刪除帳號時還沒呼叫 Apple 的撤銷 API；登入沒有 nonce 防重放。

3. API health：`http://localhost:8000/health`（應回 200）
   API ready（實際查詢 PostgreSQL 與 Redis，任一失敗回 503）：`http://localhost:8000/ready`
4. OpenAPI docs：`http://localhost:8000/docs`
   埠與綁定位址：`API_PORT`（預設 8000）、`POSTGRES_PORT`（5432）、`REDIS_PORT`（6379）都在 `.env` 設定；本機埠被占用時只改 `.env` 再 `docker compose up -d` 即可，不必改 `docker-compose.yml`（上面的網址以預設埠 8000 為例，改過請對應替換）。預設只綁 `127.0.0.1`，區網其他裝置連不到；要讓實機測試裝置連入時，才在 `.env` 設 `BIND_HOST=0.0.0.0`，並先確認 `POSTGRES_PASSWORD` 不是範本預設值。compose 不再使用固定 `container_name`，容器名稱由 compose 專案名稱決定。
   映像固定：`backend/Dockerfile` 的基底映像與 compose 的 postgres、redis 都以 digest 固定；`backend/requirements.txt` 含 hash。升級時用 `docker buildx imagetools inspect <image:tag>` 取新 digest，並以 PR 經 CI 驗證。
5. 停止：`docker compose down`（加 `-v` 會一併刪除資料卷）

貢獻方式、commit 格式與版本策略見 [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md)。

資料庫 schema 的正本是 Alembic migration（`backend/migrations/`）。`database/001_initial_schema.sql` 只保留作為審閱過的參考基準，不要在任何環境手動執行。

## Mobile app（Flutter）

App 原始碼在 `mobile/`（package `posego`，iOS bundle id 與 Android applicationId 皆為 `com.jbjob.posego`）。Flutter 版本以 FVM 固定在 `mobile/.fvmrc`，實測版本見 [docs/BUILD_MATRIX.md](docs/BUILD_MATRIX.md)。

1. 安裝 FVM 並下載專案指定的 Flutter：

   ```bash
   brew install fvm
   cd mobile
   fvm install          # 依 .fvmrc 安裝 Flutter
   fvm flutter pub get  # 同時產生 l10n 程式碼（lib/l10n/app_localizations*.dart）
   ```

2. 執行 App（需先開啟 iOS 模擬器或接上裝置）：`fvm flutter run`
3. 格式、靜態檢查與測試（與 CI 的 `analyze-test` job 相同）：

   ```bash
   fvm dart format --output=none --set-exit-if-changed .
   fvm flutter analyze --fatal-infos --fatal-warnings
   fvm flutter test
   ```

4. 建置（不簽章）：

   ```bash
   fvm flutter build ios --no-codesign --debug   # 需要 Xcode
   fvm flutter build apk --debug                 # 需要 Android SDK（platform 37）與 JDK 17
   ```

說明：

- 語系：繁體中文（zh-TW）為預設與範本語系，另附英文。字串在 `mobile/lib/l10n/app_zh.arb`（範本）與 `app_en.arb`，不要在畫面裡寫死文字。
- 主題：集中在 `mobile/lib/app/theme/`，品牌色票用 `PoseGoPalette`（ThemeExtension），目前是中性灰階，視覺方向由 #2 套用。
- 相機與姿勢辨識：畫面只依賴 `CameraService` 與 `PoseEstimator` 兩個抽象介面。相機以 camera 套件實作（`PluginCameraService`，相機資料流見 `docs/DATA_PRIVACY_SECURITY.md`）；姿勢辨識仍是 stub，尚未接 MediaPipe。
- iOS 外掛以 Swift Package Manager 整合（沒有 Podfile）。permission_handler 會依 `Info.plist` 的 `NSCameraUsageDescription` 自動啟用相機權限；若從 Xcode.app 直接建置，需設定環境變數 `PERMISSION_HANDLER_INFO_PLIST` 指向 `mobile/ios/Runner/Info.plist`（見 permission_handler_apple 的 Package.swift 說明）。
- Android：本機以 Homebrew 的 Android command line tools 建置成功；CI 的 `build-android`（debug APK）與 `build-ios`（`--no-codesign`）見 `.github/workflows/mobile-ci.yml`。Release APK 目前仍用 debug 簽章，正式簽章屬部署工作。

## Version policy

The compose file uses major-version-pinned service images (`postgres:17`, `redis:7.4`) and the backend uses Python 3.12. Before production, pin container images by immutable digest, lock Python dependencies with hashes, pin Flutter through FVM, and pin GitHub Actions to full commit SHAs. Upgrade through pull requests and CI, not floating production tags.

## Important engineering constraints

隱私與資安的威脅模型、資料流圖與各項控制的實作狀態見 [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md)。

- Camera frames and live pose landmarks stay on-device by default.
- No original photo is uploaded unless the user explicitly initiates an upload and consents.
- Never use user photos for model training by default.
- Pose similarity is coaching feedback, not a beauty score or a guarantee of a good photograph.
- Group mode, occlusion handling, and 3D pose interpretation require dedicated device testing.
- Use original, commissioned, or properly licensed pose photography. Do not scrape marketplace/product-card images.
