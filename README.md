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
├── Makefile                    # openapi-lint、openapi-check
├── redocly.yaml                # OpenAPI lint 設定
├── openapi/
│   ├── openapi.yaml
│   └── README.md
└── backend/
    ├── Dockerfile
    ├── pyproject.toml          # uv 專案設定（依賴與 ruff/mypy/pytest 設定）
    ├── uv.lock
    ├── requirements.txt        # 由 uv.lock 匯出，供 Dockerfile 使用
    ├── app/                    # settings、logging_config、middleware、errors、checks、routers/
    ├── scripts/                # check_openapi.py（合約與程式比對）
    └── tests/
```

CI workflow（`.github/workflows/`）尚未建立，由後續 issue 補上。

## Local development

1. 複製環境變數範本：`cp .env.example .env`。範本中的 `POSTGRES_PASSWORD` 只供本機開發，不得用於正式環境；`.env` 已被 `.gitignore` 排除，請勿 commit。
2. 啟動資料庫、Redis 與 API：

   ```bash
   docker compose up --build
   ```

   不經 compose、直接在本機跑 API（需自備 PostgreSQL 與 Redis，並設定 `DATABASE_URL`、`REDIS_URL`，缺少時啟動即失敗）：

   ```bash
   cd backend
   uv sync
   set -a; source ../.env; set +a
   uv run uvicorn app.main:app --reload
   ```

   品質檢查（不需要真實資料庫，測試以假依賴取代）：

   ```bash
   cd backend && uv run ruff check . && uv run mypy app scripts && uv run pytest -q
   ```

   OpenAPI 合約檢查（在 repo 根目錄）：`make openapi-lint` 與 `make openapi-check`，說明見 [openapi/README.md](openapi/README.md)。

   更新依賴後請重新匯出 Docker 用的 requirements：`uv export --no-dev --no-hashes --no-emit-project -o requirements.txt`。

3. API health：`http://localhost:8000/health`（應回 200）
   API ready（實際查詢 PostgreSQL 與 Redis，任一失敗回 503）：`http://localhost:8000/ready`
4. OpenAPI docs：`http://localhost:8000/docs`
5. 停止：`docker compose down`（加 `-v` 會一併刪除資料卷）

貢獻方式、commit 格式與版本策略見 [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md)。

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
