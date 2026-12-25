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
│   ├── PHASE0_PLAN.md
│   ├── API_CONVENTIONS.md
│   ├── CONTRIBUTING.md         # Conventional Commits 與 SemVer
│   └── agents/
├── database/
│   └── 001_initial_schema.sql
├── openapi/
│   └── openapi.yaml
├── mobile/                     # Flutter App（姿拍 PoseGo）
└── backend/
    ├── Dockerfile
    ├── requirements.txt
    └── app/
        ├── __init__.py
        └── main.py
```

CI workflow（`.github/workflows/`）尚未建立，由後續 issue 補上。

## Local development

1. 複製環境變數範本：`cp .env.example .env`。範本中的 `POSTGRES_PASSWORD` 只供本機開發，不得用於正式環境；`.env` 已被 `.gitignore` 排除，請勿 commit。
2. 啟動資料庫、Redis 與 API：

   ```bash
   docker compose up --build
   ```

3. API health：`http://localhost:8000/health`（應回 200）
4. OpenAPI docs：`http://localhost:8000/docs`
5. 停止：`docker compose down`（加 `-v` 會一併刪除資料卷）

貢獻方式、commit 格式與版本策略見 [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md)。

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
3. 靜態檢查與測試：

   ```bash
   fvm flutter analyze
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
- 相機與姿勢辨識：畫面只依賴 `CameraService` 與 `PoseEstimator` 兩個抽象介面，app shell 只注入 stub，尚未接 camera 套件與 MediaPipe。
- iOS 外掛以 Swift Package Manager 整合（沒有 Podfile）。permission_handler 會依 `Info.plist` 的 `NSCameraUsageDescription` 自動啟用相機權限；若從 Xcode.app 直接建置，需設定環境變數 `PERMISSION_HANDLER_INFO_PLIST` 指向 `mobile/ios/Runner/Info.plist`（見 permission_handler_apple 的 Package.swift 說明）。
- Android：本機以 Homebrew 的 Android command line tools 建置成功；CI 尚未建立，CI 上的 Android／iOS 建置待後續 issue 驗證。Release APK 目前仍用 debug 簽章，正式簽章屬部署工作。

The database schema is provided as a reviewed baseline. For Phase 0, use a migration tool (Alembic) in the actual backend; do not rely on manually re-running the SQL in production.

## Version policy

The compose file uses major-version-pinned service images (`postgres:17`, `redis:7.4`) and the backend uses Python 3.12. Before production, pin container images by immutable digest, lock Python dependencies with hashes, pin Flutter through FVM, and pin GitHub Actions to full commit SHAs. Upgrade through pull requests and CI, not floating production tags.

## Important engineering constraints

- Camera frames and live pose landmarks stay on-device by default.
- No original photo is uploaded unless the user explicitly initiates an upload and consents.
- Never use user photos for model training by default.
- Pose similarity is coaching feedback, not a beauty score or a guarantee of a good photograph.
- Group mode, occlusion handling, and 3D pose interpretation require dedicated device testing.
- Use original, commissioned, or properly licensed pose photography. Do not scrape marketplace/product-card images.
