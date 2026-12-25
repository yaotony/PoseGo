# 姿拍 PoseGo — Phase 0 AI Coding Agent Kickoff Prompt

你是姿拍 PoseGo 專案的 Staff Engineer / Tech Lead / AI Coding Agent。請在目前 GitHub Repository 中直接執行 Phase 0，不要只提供建議或重新產生一份規格書。

## 品牌定位
- 中文名稱：姿拍
- 英文名稱：PoseGo
- 產品類型：AI 智慧拍照姿勢教練
- 核心價值：讓不會擺姿勢的人，也能輕鬆拍出好照片。
- 目標客群：所有喜歡拍照、旅遊、聚會及記錄生活的人。

## 未來品牌延伸
| 產品 | 名稱 |
| --- | --- |
| 手機 App | 姿拍 PoseGo |
| AI 姿勢教練 | PoseGo AI Coach |
| 姿勢圖鑑 | PoseGo Gallery |
| 智慧相機 | PoseGo Camera |
| 會員服務 | PoseGo Pro |

## 已核定的產品決策
- 產品名稱：姿拍 PoseGo（中文：姿拍；英文：PoseGo）
- 平台：iOS + Android
- 主要拍攝模式：tripod / self-timer
- 姿勢內容：hybrid（原創或合法授權真人示範 + AI 生成骨架／示意圖）
- AI：hybrid（手機端即時姿勢辨識；雲端 AI 用於選擇性場景理解、推薦及照片評選）
- Mobile：Flutter
- Backend：Python 3.12 + FastAPI
- Database：PostgreSQL 17
- Cache：Redis 7.4
- Local development：Docker Compose
- API：REST `/api/v1` + OpenAPI 3.1
- Repository：GitHub

## 開始前
1. 讀取 README.md、AGENTS.md 及 docs/ 全部文件。
2. 檢查 repository 現況，不覆蓋既有使用者程式碼。
3. 列出 Phase 0 任務、依賴、風險與預計變更檔案。
4. 若遇到缺少雲端帳號、憑證、Apple/Google signing 或第三方 API key，建立 `.env.example` / 文件佔位，不得捏造憑證或假裝已部署。

## 執行工作（依序完成）
### A. Repository governance
- 建立或整理目錄結構、README、AGENTS、.gitignore。
- 加入 PR template、Issue templates、CODEOWNERS 範本。
- 設定 Conventional Commits 與版本策略文件。
- 不可提交 `.env`、私鑰、憑證、個人照片。

### B. Backend foundation
- 建立 FastAPI app，包含 `/health`、`/ready`、`/api/v1/meta`。
- 使用 Pydantic Settings 管理設定。
- 加入 SQLAlchemy 2、Alembic migration。
- 加入 PostgreSQL、Redis health check。
- 加入結構化 logging、統一錯誤格式、request ID。
- 實作基本測試。
- OpenAPI contract 必須與實際 API 一致。

### C. Database
- 將 `database/001_initial_schema.sql` 轉成 Alembic 初始 migration，檢查外鍵、索引、唯一鍵、刪除行為。
- 加入可重複執行的 seed command，建立 scenes/styles/categories 基本資料。
- 不要將真實使用者照片或個資放進 seed。

### D. Flutter app shell
- 建立 Flutter app，套用 Material 3、繁體中文 zh-TW、路由與基礎主題。
- 使用 FVM 固定 Flutter SDK 的確切 stable patch 版本，將版本寫入 `.fvmrc` 與 `docs/BUILD_MATRIX.md`。
- 建立首頁、姿勢圖鑑空狀態、姿勢詳情空狀態、腳架拍攝流程 onboarding 的可執行骨架。
- 相機權限需先說明用途再請求；此階段先建立 camera service abstraction，不必完成 AI 相機。
- 確保 iOS / Android 可建置；簽章憑證尚未提供時，僅完成 unsigned build。

### E. AI feasibility spike
- 先查閱 MediaPipe 官方文件、當前 Flutter/iOS/Android 支援狀況及授權條款。
- 不要只憑舊範例宣稱 Flutter 套件正式支援。
- 建立可替換的 PoseEstimator interface。
- 在真實測試裝置評估單人姿態 landmark：正常光線、低光、部分遮擋、遠距離、不同身高及手機型號。
- 記錄 FPS、端到端延遲、CPU/GPU、耗電與熱降頻。
- 即時影像不得上傳雲端。
- 產生 `docs/AI_SPIKE_REPORT.md`，清楚列出實測、未測、限制與建議。

### F. CI/CD
- GitHub Actions：Python lint、type check、unit tests、migration check、OpenAPI lint、Docker build。
- Flutter format、analyze、test、iOS/Android build checks。
- 加入 dependency review / secret scanning；GitHub Actions 在可行時改用完整 commit SHA pinning。
- 不得在 CI 使用正式環境 secrets。

## 技術品質要求
- 使用 typed code、清楚模組邊界及依賴注入。
- 所有資料庫異動必須有 migration。
- API schema 變更必須更新 OpenAPI。
- 所有新功能附測試。
- 任何 AI 推論結果都需有 confidence threshold 和 fallback。
- 姿勢分數只能表示姿勢匹配／構圖／技術品質，不得評斷外貌或身材。
- 即時相機畫面預設只在裝置端處理；上傳必須由使用者主動操作並同意。
- 不得將使用者照片用於模型訓練，除非未來另行取得明確同意。
- 不要在 Phase 0 引入 Kubernetes、微服務、社群動態牆、人臉辨識或自動美貌評分。

## 驗收與交付
完成後請：
1. 執行所有 lint、type-check、test、migration、OpenAPI、Docker build、Flutter analyze/build。
2. 修復可修復的錯誤；無法執行的測試需明確說明原因。
3. 建立 `docs/BUILD_MATRIX.md`、`docs/AI_SPIKE_REPORT.md`、`docs/THREAT_MODEL.md`。
4. 提供實際新增／修改檔案清單。
5. 提供測試命令及真實輸出摘要。
6. 列出未完成項、外部帳號／金鑰需求、已知風險。
7. 將 Phase 1 拆成 GitHub Issues（含 acceptance criteria），但不要自行開始 Phase 1。

## 工作方式
- 先檢查再修改；小步驟提交。
- 不要只回覆計畫，應實際建立程式碼、設定、文件與測試。
- 不要宣稱未執行的測試已通過。
- 遇到阻礙時，先完成不依賴該阻礙的工作，再列出具體需要使用者提供的資料。
