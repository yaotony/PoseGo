# 姿拍 PoseGo — 威脅模型與相機／媒體資料流

| 項目 | 內容 |
|---|---|
| 狀態 | Phase 0 草案（issue #11），Phase 1 每新增一條資料流就要更新 |
| 對照的程式版本 | `main` @ `2b2c553`（2026-12-25） |
| 對照清單 | [DATA_PRIVACY_SECURITY.md](DATA_PRIVACY_SECURITY.md) 的 data classification、default behavior、required controls、consent events、incident response |
| 相關文件 | [TECHNICAL_DECISIONS.md](TECHNICAL_DECISIONS.md)、[PRODUCT_SPEC.md](PRODUCT_SPEC.md)、[API_CONVENTIONS.md](API_CONVENTIONS.md)、[BUILD_MATRIX.md](BUILD_MATRIX.md) |

## 0. 結論

1. **目前實際的攻擊面很小**。已實作的只有後端 `/health`、`/ready`、`/api/v1/meta` 三個公開端點，其他端點一律預設需要 OIDC／JWT（#27）；App 的相機已接 camera 套件（`PluginCameraService`，#26），姿勢辨識仍是 stub（`StubPoseEstimator`）；沒有登入、沒有上傳、沒有物件儲存、沒有雲端 AI、沒有 Admin console。主要風險都在 Phase 1 要新增的資料流。
2. **已經做到的控制**（逐項對照程式，見 §5）：request ID、統一錯誤封包、log 白名單（不記本文、token、trace）、OIDC／JWT 身分驗證與預設拒絕、使用者資源過濾 helper（#27）、以 Redis 計數的每 IP／每使用者速率限制與敏感端點 fail-closed（#35）、`/ready` 不洩漏連線字串、API 容器以非 root 身分執行、GitHub Actions 以 commit SHA pin、gitleaks 與 dependency review 已設定、Flutter 版本鎖定。
3. **兩個要先處理的事實**：
   - **CI 從未實際執行**。截至 2026-12-25，repo 所有 GitHub Actions job（Backend CI、mobile-ci、Security）都沒有啟動，GitHub 回報 “The job was not started because recent account payments have failed or your spending limit needs to be increased”。所以 secret scanning、dependency review、測試這些「已設定」的控制，目前都沒有在跑。
   - **`main` 沒有分支保護**（GitHub API 回 `Branch not protected`），但 PHASE0_PLAN 要求要有。
4. **DATA_PRIVACY_SECURITY 的 8 項 required control：2 項部分做到（secret 不進版控、速率限制），6 項未實作**；consent events 只有資料表，沒有 API、畫面與伺服器端檢查。Phase 1 前必須補的控制列在 §0.1。

### 0.1 Phase 1 前必須補的控制與負責角色

「Phase 1 前」的定義：該資料流的功能合併進 `main` 之前要做好，最晚在任何外部使用者（含封閉測試）接觸前完成。威脅編號見 §4。

| # | 控制 | 對應威脅 | 負責角色 |
|---|---|---|---|
| 1 | 恢復 GitHub Actions 帳務並確認 `main` 綠燈；`main` 開分支保護（必須 PR、必要 status check、禁止 force push） | SUP-02、SUP-03 | Owner |
| 2 | OIDC／JWT 身分驗證，預設拒絕；所有使用者資源以目前使用者過濾（防 IDOR）。**已實作（#27）**；提供者定為 Google＋Apple，後端多 issuer 驗證已實作（#64）；剩 Apple token 效期與撤銷（§9 Q10、Q11）與每個新的使用者資源端點都要用 `get_owned_or_404`／`scope_to_user`（`/favorites`、`/sessions` 已依此實作並有 IDOR 測試，#39） | API-01、API-02 | 後端工程 |
| 3 | 速率限制、上傳與雲端 AI 每日配額；Redis 故障時上傳與 AI fail-closed。**速率限制與 fail-closed 機制已實作（#35）**；剩上傳意圖與雲端 AI 的每日配額（端點實作時加），以及這些端點都要加 `@sensitive` | API-06、RDS-03、OBJ-05 | 後端工程 |
| 4 | 外部測試環境的 TLS（含 HSTS、禁止 cleartext）與 secret manager | API-09、SEC-01、AI-04 | 平台／DevOps |
| 5 | 同意資料模型修正（§6）與伺服器端同意檢查（簽發上傳 URL 前、送供應商前各查一次）。**部分（#40）**：§6 資料模型、只新增 trigger、同意與撤回 API 已實作；伺服器端檢查點等雲端功能實作時做（CON-01、CON-05） | CON-01～CON-05 | 後端工程、法務 |
| 6 | 保存期限與刪除流程：帳號、照片物件、評論、供應商端資料；處理刪帳號後的無主照片。**部分（#40）**：`DELETE /api/v1/me` 刪除帳號與所有關聯資料（不留無主 session、照片紀錄）、拍攝 session 依 `DATA_RETENTION_DAYS` 排程清除（`python -m app.retention`，預設 365 天暫定）；照片物件、評論、供應商端資料待建置 | DB-04、DB-06、OBJ-04 | 後端工程、Owner |
| 7 | 私有 bucket、短效簽名 PUT URL、上傳檔案驗證與重新編碼 | OBJ-01～OBJ-04 | 平台／DevOps、後端工程 |
| 8 | 雲端 AI 供應商盡職調查（保留期、訓練用途、區域、次處理者、DPA）與輸出防護 | AI-01～AI-05 | Owner、法務、後端工程 |
| 9 | Admin console：SSO＋MFA、RBAC、稽核軌跡、預設看不到使用者照片 | ADM-01～ADM-05、ADM-07 | 後端工程、平台／DevOps |
| 10 | Mobile：新增依賴的網路行為審查、log 政策、相機生命週期、權限最小化、備份政策、上傳前移除 EXIF | DEV-01～DEV-04、DEV-07、PHO-01、PHO-02 | Mobile 工程、隱私負責人 |
| 11 | 隱私權政策與同意文字依台灣個資法及目標市場法規審閱 | §5 R-8 | 法務、Owner |
| 12 | 事件回應：指定負責人與聯絡清單、憑證清單與輪替程序（§8 第 0 步） | §8 | Owner、平台／DevOps |

### 0.2 角色

團隊目前很小，一人可兼多個角色；未指派前由 Owner 兼任。

| 角色 | 職責 |
|---|---|
| Owner（產品負責人） | 風險接受與優先順序、供應商與法務決策、帳務與 repo 設定 |
| 後端工程 | API、資料庫、worker、授權、同意與刪除流程 |
| Mobile 工程 | 相機、裝置端辨識、本機儲存、上傳前處理、權限 |
| 平台／DevOps | 部署、TLS、secret manager、物件儲存、資料庫與 Redis 設定、log 集中、CI |
| 隱私與資安負責人 | 維護本文件、審查資料流變更、主持事件回應（未指派前由 Owner 兼任） |
| 法務／個資顧問 | 隱私權政策、同意文字、通報義務、供應商 DPA |
| 內容營運 | 使用 Admin console 管理姿勢內容與授權來源 |

### 0.3 時程標記

- **P1 前**：見 §0.1 的定義。
- **上線前**：公開上架（App Store／Google Play）前完成。
- **可延後**：風險低，或對應功能還沒排程。
- **已完成**：程式已實作並有測試，之後維持即可。

## 1. 範圍與方法

- 範圍：使用者裝置上的 App、PoseGo API、PostgreSQL、Redis、未來的物件儲存、雲端 AI 供應商、身分提供者、Admin console、CI 與供應鏈。
- 方法：先畫資料流與信任邊界（§3），再依資產用 STRIDE 列威脅（§4）。STRIDE：S 偽冒、T 竄改、R 否認、I 資訊外洩、D 阻斷服務、E 權限提升。
- 每條威脅的「現狀」只寫程式裡看得到的東西；設計目標但還沒實作的，一律寫「未實作」。

## 2. 系統邊界與資產

### 2.1 元件與現狀

| 元件 | 現狀（對照 `2b2c553`） | 位置 |
|---|---|---|
| 姿拍 App（Flutter） | 畫面只依賴 `CameraService`、`PoseEstimator`、`CameraPermissionGateway` 三個介面；相機走 camera 套件（`PluginCameraService`），姿勢辨識是 stub，權限走 permission_handler。Android main manifest 宣告 `CAMERA`、限定 Android 9 以下的 `WRITE_EXTERNAL_STORAGE`（`maxSdkVersion=28`，供存進相簿；移除 camera 套件合併進來的 `RECORD_AUDIO`）與 `INTERNET`（#39 加入，用於登入後同步收藏與上傳拍攝 session metadata；啟動參數沒有 `POSEGO_API_BASE_URL` 時不會連線）。登入狀態由可注入的 `AuthSession` 提供，目前沒有登入畫面，只有開發用的假 token。iOS 有 `NSCameraUsageDescription` 與 `NSPhotoLibraryAddUsageDescription`（只新增），沒有 ATS 例外 | `mobile/lib/core/`、`mobile/android/app/src/main/AndroidManifest.xml`、`mobile/ios/Runner/Info.plist` |
| PoseGo API（FastAPI） | 已實作 `/health`、`/ready`、`/api/v1/meta`，三者以 `@public` 標記為公開；其他路由由 app 層級依賴預設要求 OIDC JWT（`app/auth.py`，#27）。OpenAPI 根層級 `security` 預設 `bearerAuth`，公開端點以 `security: []` 覆寫。`/favorites`、`/sessions` 已實作（#39），`/consents`、`DELETE /me` 已實作（#40，皆為 `@sensitive`），皆以目前使用者過濾；`x-status: planned` 的 `/poses`、`/recommendations` 尚未實作 | `backend/app/`、`openapi/openapi.yaml` |
| PostgreSQL 17 | schema 由 Alembic 0001 建立（0002 為 #34：`poses` 加 `gender`、`framing`；0003 為 #39：`favorites` 改以 pose slug 識別，`sessions` 加 metadata 欄位；0004 為 #40：`consent_records` 依 §6 修正；0005 為 #64：`users` 加 `auth_issuer`，唯一鍵改成 (auth_issuer, auth_subject)；0006 為 #96：`subscriptions` 重建為商店收據結構），含 `users`、`consent_records`、`photo_records`、`photo_evaluations`、`ai_usage_logs` 等；目前只有 seed 寫入公開參考資料 | `backend/migrations/`、`backend/app/db/models.py` |
| Redis 7.4 | `/ready` ping；速率限制計數（#35）：key 為 `posego:rl:{ip|user}:{SHA-256 前 32 字元}:{時間窗}`，隨時間窗過期，不存原始 IP、token 或 `sub` | `backend/app/checks.py`、`backend/app/rate_limit.py` |
| 物件儲存 | 未建置。TECHNICAL_DECISIONS 決定正式環境用 S3 相容私有儲存 | — |
| 雲端 AI 供應商 | 未選定。TECHNICAL_DECISIONS 決定以 provider-neutral adapter 串接 | — |
| 身分提供者（OIDC） | Google（主要提供者）＋ Apple（選用，#64）。API 依 token 的 `iss` 選提供者，以該提供者在設定中的 JWKS 驗簽章（`OIDC_ISSUER`、`OIDC_AUDIENCE`、`OIDC_JWKS_URL`，Apple 為 `OIDC_APPLE_*`）；使用者以 (正規 issuer, `sub`) 對應 `users.auth_issuer`＋`users.auth_subject`（migration 0005）。本機與 CI 用 `scripts/dev_auth.py`／測試內動態產生的 RSA 金鑰 | `backend/app/auth.py`、`.env.example` |
| Admin console | 未建置（PRODUCT_SPEC 把內容管理 CRUD 列為 P0） | — |
| CI 與 repo | `.github/workflows/` 有 backend-ci、mobile-ci、security 三個 workflow，但目前都因帳務問題沒有執行；`main` 沒有分支保護 | `.github/` |

### 2.2 資料分類

C1～C5 沿用 DATA_PRIVACY_SECURITY 的分類；C0、S 是本文件補充，用來標示資料流圖上的公開內容與憑證。

| 代號 | 分類 | 來源 |
|---|---|---|
| C0 | 公開內容：姿勢圖鑑、示範圖、骨架圖、姿勢模板 | 本文件補充 |
| C1 | 帳號識別與偏好（個資）；同意記錄也歸在這類，另有法律舉證用途 | DATA_PRIVACY_SECURITY |
| C2 | 姿勢 landmark（與使用者或 session 連結時可能是個資） | DATA_PRIVACY_SECURITY |
| C3 | 原始照片與影像（高度敏感）；雲端 AI 對照片的評論屬照片衍生資料，比照 C3 | DATA_PRIVACY_SECURITY（衍生資料比照為本文件建議） |
| C4 | 帳單收據與訂閱狀態（財務／帳號 metadata） | DATA_PRIVACY_SECURITY |
| C5 | 營運 log：不得含照片、access token 或不必要的個資 | DATA_PRIVACY_SECURITY |
| S | 憑證與金鑰：資料庫密碼、供應商 API key、簽章金鑰、JWT 簽章金鑰 | 本文件補充 |

### 2.3 資產

| 資產 | 分類 | 所在位置 | 現狀 |
|---|---|---|---|
| 即時相機影格 | C3 | 裝置記憶體（不落地） | camera 套件的原生預覽 texture，未開影像串流，不錄音（#26） |
| 即時 landmark（`PoseFrame`） | C2 | 裝置記憶體 | stub，模型評估中（#10） |
| 拍攝的照片（`CapturedPhoto`） | C3 | App 私有目錄（拍完由暫存目錄搬入）；使用者按下才新增到系統相簿 | camera 套件 `takePicture` 寫出的 JPEG，`LocalPhotoStore` 搬進私有目錄，不上傳（#26、#30） |
| 同意記錄 | C1 | 伺服器 `consent_records`；裝置 shared_preferences 存目前決定與待送 | 已實作（#40）：`/api/v1/consents` 只新增、伺服器時間；App 登入後同步雲端用途，裝置端用途只存本機；刪帳號後只留假名化紀錄（§6） |
| 帳號與偏好 | C1 | `users`、`user_preferences` | 只有資料表 |
| 拍攝 session 與推薦紀錄 | C1 | `sessions`、`session_participants`、`recommendations` | `sessions` 已能由 App 上傳（#39），只含 metadata：姿勢 slug、場景 slug、開始與結束時間、張數、是否用自動倒數；沒有照片與關鍵點欄位。其餘只有資料表 |
| 姿勢收藏 | C1 | `favorites`（以 pose slug 識別）；裝置端 shared_preferences 快取 | 已實作（#39） |
| 上傳的照片 | C3 | 私有 bucket；`photo_records.storage_key` | 未建置 |
| 照片評論 | C3 衍生 | `photo_evaluations` | 只有資料表 |
| AI 用量 | C5、C4 | `ai_usage_logs` | 只有資料表 |
| 訂閱 | C4 | `subscriptions`；裝置 shared_preferences 快取會員狀態 | 已實作（#96）：App Store／Google Play 內購，`/api/v1/subscriptions/verify` 由伺服器向商店驗證後才寫入；只存平台、product id、original transaction id、狀態、環境、到期日，不存收據原文與付款資料，收據不寫 log；同一筆交易只綁一個帳號（409）；非 local 環境沒有商店金鑰時一律 503，不會退回 stub |
| 姿勢內容 | C0 | `poses`、`pose_assets`、`pose_keypoints` 等；未來的公開資產儲存 | seed 為合成資料，資產 URL 為 `placeholder://` |
| 營運 log | C5 | API stdout（JSON） | 已實作白名單格式；集中保存未定 |
| 憑證與金鑰 | S | 本機 `.env`（不進版控）；正式環境未定 | secret manager 未選定 |

### 2.4 信任邊界

| 代號 | 邊界 | 說明 |
|---|---|---|
| TB1 | 使用者裝置 | 即時影格、landmark、未上傳的照片只在這裡。離開 TB1 的任何使用者資料都需要使用者主動操作與對應的同意 |
| TB2 | 公開網路 | 裝置與後端之間，必須 TLS |
| TB3 | 後端內網 | API、PostgreSQL、Redis、評論 worker。部署方式未定 |
| TB4 | 物件儲存 | 雲端儲存服務，私有 bucket |
| TB5 | 外部供應商 | 雲端 AI 供應商、身分提供者；資料一旦送出就受對方條款約束 |
| TB6 | 管理端 | Admin console 與管理員的瀏覽器 |

## 3. 資料流圖

### 3.1 系統脈絡

虛線框內標「未建置」的元件是設計目標，不代表已實作。

```mermaid
flowchart LR
  subgraph TB1["TB1 使用者裝置（iOS／Android）"]
    App["姿拍 App（Flutter）"]
  end
  subgraph TB3["TB3 後端內網（部署方式未定）"]
    API["PoseGo API（FastAPI）"]
    PG[("PostgreSQL 17")]
    RD[("Redis 7.4")]
    WK["評論 worker（未建置）"]
  end
  subgraph TB4["TB4 物件儲存（未建置）"]
    BKT[("私有 bucket：使用者照片")]
    PUB[("公開內容：示範圖、骨架圖")]
  end
  subgraph TB5["TB5 外部供應商（未選定）"]
    AI["雲端 AI 供應商"]
    IDP["身分提供者 OIDC"]
  end
  subgraph TB6["TB6 管理端（未建置）"]
    ADM["Admin console"]
  end
  App -->|"TB2 HTTPS：C1 帳號、C0 姿勢內容"| API
  App -->|"登入：C1"| IDP
  App -->|"TB2 HTTPS：C3 照片（使用者主動且同意後）"| BKT
  PUB -->|"C0"| App
  API -->|"C1、C2、C3 衍生、C5"| PG
  API -->|"速率限制計數（不含個資內容）"| RD
  API --> WK
  WK -->|"C3"| BKT
  WK -->|"C3 照片＋固定提示詞"| AI
  ADM -->|"TB2 HTTPS：C0 內容管理"| API
  ADM -->|"登入＋MFA"| IDP
```

### 3.2 即時教練流程（全部在裝置端）

```mermaid
flowchart LR
  subgraph DEVICE["TB1 使用者裝置：框內資料不離開裝置"]
    CAM["相機感測器"]
    CS["CameraService<br/>PluginCameraService（camera 套件）"]
    PE["PoseEstimator<br/>裝置端模型（MediaPipe 評估中，#10）"]
    CMP["姿勢比對<br/>確定性幾何與信心門檻"]
    TPL[("姿勢模板快取")]
    UI["教練提示<br/>文字、語音、震動"]
    SH["手動快門、倒數、連拍"]
    STORE[("本機照片<br/>App 沙盒或系統相簿")]
    CAM -->|"C3 影格（記憶體，不落地）"| CS
    CS -->|"C3 影格"| PE
    PE -->|"C2 landmark（PoseFrame）"| CMP
    TPL -->|"C0 模板"| CMP
    CMP -->|"修正指令（不含影像與座標）"| UI
    CMP -->|"姿勢穩定後自動倒數（可選）"| SH
    CS -->|"預覽"| SH
    SH -->|"C3 照片"| STORE
  end
  API["PoseGo API（TB3）"]
  API -->|"TB2 HTTPS：C0 姿勢內容與模板"| TPL
  PE -.-x|"禁止：影格與 landmark 不得送出裝置"| API
  STORE -.-x|"禁止：未經使用者主動上傳與同意不得送出"| API
```

重點：

- 影格與 landmark 不寫入檔案、不送出裝置，也不進 log 或當機回報（DATA_PRIVACY_SECURITY default behavior 1、2、7）。
- AI 失效時，手動快門與取消倒數仍可用（`CameraService` 介面註解的要求；PRODUCT_SPEC reliability）。
- 唯一跨越 TB1 的是下載公開的姿勢內容與模板（C0）。

### 3.3 可選上傳流程（雲端照片評論，設計目標，未實作）

```mermaid
flowchart TB
  subgraph D["TB1 使用者裝置"]
    U["使用者主動按「請 AI 評論」"]
    CC{"已有此用途的有效同意？"}
    CF["同意畫面<br/>用途、政策版本、可隨時撤回"]
    LOCAL[("本機照片")]
    PREP["上傳前處理<br/>移除 EXIF／GPS、限制尺寸、重新編碼"]
    RES["顯示評論"]
    WD["撤回同意或刪除資料"]
  end
  subgraph B["TB3 後端內網"]
    API["PoseGo API<br/>驗證身分、伺服器端同意檢查、配額"]
    PG[("PostgreSQL<br/>consent_records、photo_records<br/>photo_evaluations、ai_usage_logs")]
    RD[("Redis<br/>速率限制計數")]
    WK["評論 worker<br/>送出前再查一次同意"]
  end
  subgraph S["TB4 物件儲存"]
    BKT[("私有 bucket<br/>加密、封鎖公開存取<br/>生命週期規則自動刪除")]
  end
  subgraph V["TB5 雲端 AI 供應商"]
    AI["多模態模型<br/>不保留、不訓練（依 DPA）"]
  end
  U --> CC
  CC -->|"否"| CF
  CF -->|"1. TB2 送出同意事件：C1"| API
  API -->|"2. 寫入同意事件：C1"| PG
  CF -->|"同意後"| PREP
  CC -->|"是"| PREP
  LOCAL -->|"C3"| PREP
  PREP -->|"3. TB2 建立上傳意圖：C1＋檔案大小與型別"| API
  API -->|"4. 檢查配額"| RD
  API -->|"5. 回傳短效簽名 PUT URL"| PREP
  PREP -->|"6. TB2 HTTPS 直傳：C3 照片"| BKT
  API -->|"7. 建立評論工作"| WK
  WK -->|"8. 以服務憑證讀取：C3"| BKT
  WK -->|"9. C3 照片＋固定提示詞"| AI
  AI -->|"10. 評論文字：C3 衍生"| WK
  WK -->|"11. 寫入評論、模型版本與用量：C3 衍生、C5"| PG
  WK -->|"12. 評論完成後刪除原始照片"| BKT
  API -->|"13. TB2 回傳評論：C3 衍生"| RES
  WD -->|"14. TB2 撤回或刪除請求：C1"| API
  API -->|"15. 取消排隊工作、刪除物件與評論"| BKT
```

重點：

- 上傳一定由使用者主動觸發（default behavior 3）；照片直傳 bucket，不經 API 轉送（API_CONVENTIONS「create-upload-intent＋direct signed upload」）。
- 同意由伺服器判斷，用戶端的同意狀態只是快取；簽發上傳 URL（步驟 5）與送出供應商（步驟 9）前各查一次。
- 簽名 URL 只用於上傳，評論以文字由 API 回傳，不發 GET URL 給用戶端。
- 原始照片的保存期限（步驟 12）與評論的保存期限待 Owner 決定（§9）。
- 雲端場景分析（cloud scene analysis）走同一套流程，但用途（purpose）不同，要另外取得同意。

## 4. 威脅清單（STRIDE）

欄位：編號、STRIDE、威脅、影響、現狀（對照程式）、對應控制、負責角色、時程。

### 4.1 裝置端：即時影格與 landmark（DEV）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| DEV-01 | I | 第三方 SDK（分析、當機回報、廣告、模型下載）把影格、landmark 或照片送出裝置 | 高：違反「即時影像不離開裝置」的核心承諾 | `pubspec.yaml` 直接依賴只有 camera、gal、go_router、intl、path_provider、permission_handler，沒有分析或當機回報 SDK（#39 的同步用 `dart:io` HttpClient，沒有新增依賴）；`PoseEstimator`、`CameraService` 介面註解要求不得送出；網路行為只有 `core/api/http_posego_api_client.dart` 對設定的 API 位址送收藏與 session metadata，不含影格、landmark 或照片（#39 起 main manifest 有 `INTERNET`） | 新增依賴的 PR 要說明網路與資料行為；當機回報關閉截圖與自訂附件；App Store 隱私標籤與 Play Data safety 依實際 SDK 填寫；在 main manifest 加 `INTERNET` 的 PR 同時更新本文件 | Mobile 工程、隱私負責人 | P1 前 |
| DEV-02 | I | 除錯 log（`print`、`debugPrint`、logger）輸出 landmark 或影格資訊，進入 logcat／Console 或當機回報 | 中 | `analysis_options.yaml` 引用 `flutter_lints`（含 `avoid_print`）；沒有 mobile logging 政策 | 訂定 mobile log 白名單；release 版關閉 debug log；landmark 只在 debug overlay 顯示 | Mobile 工程 | P1 前 |
| DEV-03 | I、E | App 進背景或離開拍攝畫面後相機仍在擷取 | 高：使用者不知情的拍攝 | `CaptureSessionScreen` 在 `inactive／hidden／paused` 與離開畫面時呼叫 `CameraService.dispose()`，回前景重新查詢權限後開啟；`PluginCameraService` 依序執行開關相機；有 widget test 與單元測試（#26） | `AppLifecycleState.inactive／paused` 時停止相機與辨識，並加測試；系統相機指示燈是最後防線 | Mobile 工程 | P1 前 |
| DEV-04 | I | 要求超出需要的權限（麥克風、完整相簿讀取、位置） | 中：擴大可蒐集的資料 | 只宣告 `CAMERA` 與 `NSCameraUsageDescription`；存進相簿只加 `NSPhotoLibraryAddUsageDescription`（只新增）與 Android 9 以下的 `WRITE_EXTERNAL_STORAGE`（`maxSdkVersion=28`），不宣告任何讀取相簿權限（#30） | 存到相簿只用新增權限（iOS `NSPhotoLibraryAddUsageDescription`；Android 透過 MediaStore 寫入，不要求讀取權限）；連拍不錄音、不取位置 | Mobile 工程 | P1 前 |
| DEV-05 | T | 下載的姿勢模板被竄改（中間人或後台誤植），導致錯誤或危險的姿勢提示 | 中 | 沒有下載流程；`pose_keypoints.version`、`poses.safety_notes` 欄位存在 | HTTPS；模板版本化；後台發布需審核（ADM-02） | 後端工程、內容營運 | 可延後 |
| DEV-06 | I | 系統多工畫面快照或螢幕錄影擷取相機預覽 | 低：使用者自己的裝置 | 未處理 | 視需要在拍攝畫面進背景時遮蔽預覽 | Mobile 工程 | 可延後 |
| DEV-07 | D | 辨識失效（過熱、低光、模型錯誤）讓使用者無法拍照 | 中：核心功能不可用 | `CameraService` 介面註解規定手動快門與取消倒數不依賴 AI；目前是 stub | 加入「完全沒有 `PoseFrame` 時仍可拍照」的測試；正式實作接上後保留 | Mobile 工程 | P1 前 |

### 4.2 裝置端：照片（PHO）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| PHO-01 | I | App 資料被系統備份帶出裝置（Android Auto Backup、iOS iCloud 備份） | 低（已緩解）：私有照片不進備份；其他 App 資料仍依 OS 預設備份 | 已排除備份（#61）：照片存放於 App 私有目錄 `Application Support/photos`（#30）。Android 12 以上 `res/xml/data_extraction_rules.xml`（cloud-backup 與 device-transfer 皆排除 `file` domain 的 `photos`；`filesDir` 即 path_provider 的 Application Support）、Android 11 以下 `res/xml/backup_rules.xml`（`android:fullBackupContent`），manifest 已引用；iOS 在照片目錄建立或首次使用時由 `BackupExclusion` adapter 經 MethodChannel 設定 `NSURLIsExcludedFromBackupKey`（`LocalPhotoStore` 有單元測試）。使用者主動「存進相簿」的照片在系統相簿，不在排除範圍 | 已排除；殘餘風險：排除設定失敗時不阻擋拍照（下次使用重試）；iOS 設定須實機驗證 | Mobile 工程、Owner | 已完成（#61），待實機驗證 |
| PHO-02 | I | 上傳的照片帶有 EXIF（GPS、時間、裝置資訊） | 高：位置外洩 | 沒有上傳流程 | 上傳前移除 metadata 並重新編碼；worker 送供應商前再處理一次 | Mobile 工程、後端工程 | P1 前 |
| PHO-03 | I | 裝置遺失或被他人解鎖後瀏覽照片 | 中 | 依賴作業系統加密與鎖定 | 視需要提供 App 內鎖定 | Mobile 工程 | 可延後 |

### 4.3 同意記錄（CON）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| CON-01 | T、E | 用戶端竄改本機同意狀態，或直接呼叫 API，繞過同意取得上傳 URL | 高：未經同意處理照片 | 沒有相關端點 | 伺服器在簽發上傳 URL 與送出供應商前都查有效同意與最低政策版本 | 後端工程 | P1 前 |
| CON-02 | R | 使用者否認曾同意，或無法證明當時顯示的條款內容 | 高：法遵舉證 | **部分（#40）**：`consent_records` 補上 `policy_locale`、`policy_text_sha256`、`source`、`app_version`、`request_id`，時間以伺服器為準。條款全文尚未定稿，App 目前雜湊的是畫面上該項目的標題與說明 | 條款全文定稿後依版本與語系存檔，App 改雜湊全文 | 後端工程、法務 | P1 前 |
| CON-03 | R | 刪除帳號時同意記錄被一併刪除，失去同意與撤回的舉證 | 中 | **已實作（#40，暫定）**：外鍵改 `ON DELETE SET NULL`，刪帳號先撤回所有有效同意，再留以 `subject_ref`（HMAC(OIDC sub)）對應的假名化紀錄（`test_delete_account_removes_all_user_data`）。保存期間待 Q2 | Owner 決定 Q2 後，若改成全刪或限期，加對應的清除排程 | 後端工程、Owner | P1 前 |
| CON-04 | T | 同意記錄被就地修改（改 granted 或 recorded_at），沒有歷史 | 中 | **已實作（#40）**：trigger `consent_records_append_only` 擋下 DELETE、`withdrawn_at` 與 `user_id`（只能改成 NULL）以外的 UPDATE，`withdrawn_at` 只能設定一次（`test_consent_records_are_append_only`） | 正式環境的執行期資料庫角色另外只給 INSERT、SELECT、UPDATE（DB-02） | 後端工程 | 已完成 |
| CON-05 | I | 撤回同意後，已上傳或排隊中的照片仍被處理 | 高 | 沒有相關流程 | 撤回時取消排隊工作並刪除原始照片；worker 送出前再查一次同意 | 後端工程 | P1 前 |

### 4.4 API（API）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| API-01 | S | 沒有身分驗證，任何人都能冒用使用者 | 高 | **已實作（#27）**：`require_authentication` 掛在 app 層級，除 `@public` 端點外一律要求 Bearer JWT（新端點不加註就需要登入，`test_unannotated_endpoint_requires_token`、`test_included_router_endpoint_requires_token`）。以 JWKS 驗簽章，演算法白名單只收 RS*／PS*／ES*（HS*、none 在設定與驗證兩處都拒絕），必驗 iss、aud、exp、iat、sub；PyJWKClient 快取 JWKS，遇未知 kid 強制重抓一次（輪替），兩次強制重抓之間有冷卻時間（`OIDC_JWKS_REFRESH_COOLDOWN_SECONDS`，預設 60 秒），亂編 kid 不能讓 API 不斷去打提供者；JWKS 抓不到回 503 fail closed。**多 issuer（#64）**：Google＋Apple，`MultiIssuerVerifier` 先讀 token 的 `iss`（未驗簽，只用來選提供者），不在設定清單就在發出任何網路請求前回 401；JWKS 網址只來自設定、絕不從 token 推導（防 SSRF）；每個提供者只用自己的 JWKS，金鑰不能互通；設定啟動時檢查各提供者 issuer 不重疊。使用者身分是 (正規 issuer, sub)，Google 的兩種 iss 寫法對應同一個使用者（`tests/test_auth_providers.py`）。缺 token、過期、簽章錯、iss／aud 不符皆回統一錯誤封包 401＋`WWW-Authenticate`；帳號非 active 回 403（`tests/test_auth.py`、`tests/test_auth_users.py`）。非 `APP_ENV=local` 時每個提供者的 JWKS 都必須 https。剩：Apple token 效期、撤銷與 nonce（§9 Q10～Q12） | 正式環境依 README「登入」設定 `OIDC_*`、`OIDC_APPLE_AUDIENCE`；token 撤銷與 refresh 策略見 §9 Q10、Q11 | 後端工程、Owner | 已完成（Apple 效期與撤銷待決定） |
| API-02 | E | IDOR：以外洩或猜到的 UUID 存取他人的 session、照片、評論 | 高 | **已實作（#27，機制）**：`get_current_user` 以 token `sub` 取得目前使用者；`scope_to_user` 在查詢加 `user_id = 目前使用者`，`get_owned_or_404` 對他人或不存在的資源回同樣的 404；以測試用 sessions 端點驗證（`test_other_users_session_is_404`、`test_list_only_returns_own_sessions`，含 `user_id` 為 NULL 的列不外露）。正式的 `/favorites`、`/sessions` 端點已實作（#39）並各自有 IDOR 測試（`tests/test_favorites_sessions_api.py`：列表只含自己的、刪他人的收藏回 404 且資料還在、同一個 `client_session_id` 不會撞到他人的紀錄、他人的分頁 cursor 取不到資料）。`photo_records` 仍只透過 `sessions.user_id` 連到使用者 | 新的使用者資源端點一律經過這兩個 helper 並各自補 IDOR 測試（code review 檢查）；評估在 `photo_records` 直接加 `user_id` | 後端工程 | 已完成（機制），各端點實作時維持 |
| API-03 | I | 錯誤回應洩漏例外訊息、trace 或連線字串 | 中 | **已實作（#4）**：統一錯誤封包；未預期例外回固定訊息（`test_unexpected_exception_envelope_hides_details`）；`/ready` 失敗只回固定訊息，測試驗證不含密碼與主機（`test_ready_database_failure`） | 新端點沿用 `errors.py` | 後端工程 | 已完成 |
| API-04 | I | log 寫入請求本文、Authorization、token、trace 或個資 | 中 | **已實作（#4）**：`logging_config.py` 只輸出白名單欄位（timestamp、level、logger、message、request_id、method、path、status、duration_ms、error_type）；middleware 不讀本文，例外只記類型；`test_log_excludes_body_token_and_trace` 驗證。注意 `path` 會被記錄（不含 query string） | 路徑不得放 email 等個資，必要時改記 route template；加使用者識別時只記內部 UUID | 後端工程 | 已完成（持續維持） |
| API-05 | R | 無法追溯誰在何時做了什麼 | 中 | **部分**：每個請求有 `X-Request-ID`（接受符合 `^[A-Za-z0-9._\-]{1,128}$` 的用戶端值，否則產生 UUID），寫入 JSON access log 與錯誤封包；log 沒有操作者，集中保存與期限未定 | access log 加使用者 UUID；集中 log 與保存期限；敏感操作另見 ADM-03 | 後端工程、平台／DevOps | P1 前（操作者）、上線前（集中保存） |
| API-06 | D | 沒有速率限制，暴力嘗試或大量呼叫雲端 AI 造成成本與可用性問題 | 高：雲端 AI 直接產生費用 | **已實作（#35，一般速率限制）**：app 層級依賴依序為 `limit_by_ip` → `require_authentication` → `limit_by_user`，所以 token 錯誤的請求也計入每 IP 額度；Redis 固定時間窗計數，超限回統一錯誤封包 429（`rate_limited`）＋`Retry-After`（`tests/test_rate_limit.py`）。限制值由 `RATE_LIMIT_*` 設定（預設每 IP 300、每使用者 120／60 秒）；OpenAPI 每個 operation 列 429，API_CONVENTIONS 已補。限制：固定時間窗交界最多放行兩倍額度；來源 IP 依 uvicorn `request.client`，部署在代理後要設 `FORWARDED_ALLOW_IPS` 只信任自家代理；行動網路 CGNAT 多人共用 IP | 上傳意圖與雲端 AI 的每日配額（端點實作時加）；正式環境依實際流量調整限制值並設定 `FORWARDED_ALLOW_IPS` | 後端工程、平台／DevOps | 一般限制已完成；每日配額 P1 前 |
| API-07 | D | 沒有請求本文大小上限 | 中 | 程式與 uvicorn 啟動參數都沒有設定本文大小上限 | 在 ingress 限制本文大小；照片走直傳，不經 API | 平台／DevOps | P1 前 |
| API-08 | I | `/docs`、`/redoc`、`/openapi.json` 在所有環境公開；`/ready` 回應含 `environment` | 低 | `main.py` 沒有依 `APP_ENV` 關閉文件端點 | production 關閉或加驗證；`/ready` 只供內部探針 | 後端工程 | 上線前 |
| API-09 | I、T | 傳輸未加密，被竊聽或竄改 | 高 | uvicorn 以 HTTP 監聽 `0.0.0.0:8000`，TLS 終止點未定（部署方式未定）；iOS 沒有 ATS 例外（預設只允許 HTTPS）；Android release 目前沒有網路權限 | 邊緣 TLS 1.2 以上與 HSTS；Android 以 network security config 禁止 cleartext；release 不得加 ATS 例外 | 平台／DevOps、Mobile 工程 | P1 前 |
| API-10 | T | 注入（SQL、JSONB 查詢、標頭） | 高 | SQLAlchemy 2 ORM 與 psycopg 參數化；Pydantic 驗證輸入；`X-Request-ID` 有格式驗證；`/favorites`、`/sessions` 的輸入以 Pydantic 驗證（slug 只允許 `[a-z0-9-]`、`extra=forbid`、數值範圍、時間需帶時區） | 禁止字串拼接 SQL，code review 檢查；JSONB 欄位以 Pydantic schema 驗證 | 後端工程 | P1 前 |

### 4.5 PostgreSQL（DB）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| DB-01 | I | 靜態資料與備份未加密 | 高 | 正式環境未定；本機 compose 是一般 volume | 託管資料庫啟用儲存加密與加密備份；備份保存期限納入刪除政策 | 平台／DevOps | 上線前 |
| DB-02 | E | API 執行身分有 DDL 權限，被入侵時可改 schema 或刪表 | 高 | `docker-entrypoint.sh` 以同一個 `DATABASE_URL` 執行 `alembic upgrade head` 再啟動 API | migration 角色與執行期角色分開；執行期角色沒有 DDL，對 `consent_records` 沒有 DELETE | 平台／DevOps、後端工程 | 上線前 |
| DB-03 | I | 本機 compose 把 5432 對主機所有介面開放，密碼是 `.env.example` 的開發預設值 | 低：只有合成資料 | `docker-compose.yml` `ports: "5432:5432"` | 改綁 `127.0.0.1`（另開票，本票不改程式） | 平台／DevOps | 可延後 |
| DB-04 | I | 照片衍生資料與請求內容（`photo_evaluations.details`、`recommendations.request_context` 等 JSONB）無限期累積 | 中 | **部分（#40）**：拍攝 session（連帶 `photo_records`、`photo_evaluations`）超過 `DATA_RETENTION_DAYS`（預設 365，暫定）由 `python -m app.retention` 清除；`recommendations` 等其他表沒有保存期限 | 訂定保存期限並排程清除；JSONB 內容以白名單 schema 限制 | 後端工程、Owner | P1 前 |
| DB-06 | I | 刪除帳號後照片殘留：`sessions.user_id` 為 `ON DELETE SET NULL`，`photo_records` 透過 `sessions` 關聯，刪除使用者後照片紀錄與 `storage_key` 變成無主資料，bucket 物件不會被刪除；`recommendations`、`ai_usage_logs` 的 `user_id` 也是 SET NULL | 高：違反刪除承諾 | **部分（#40）**：`DELETE /api/v1/me` 先刪該使用者的 `sessions`（連帶 `photo_records`、`photo_evaluations`）與 `recommendations`，再刪 `users`，不留無主資料（`test_delete_account_removes_all_user_data`）；`ai_usage_logs` 仍為 SET NULL（目前沒有寫入）。bucket 尚未建置 | 刪除流程先刪 bucket 物件與 `photo_records`，再處理使用者；定期掃描無主物件；確認 SET NULL 留存的資料確實無法再識別個人 | 後端工程 | P1 前 |

（DB-05 併入 CON-03、CON-04，不另列。）

### 4.6 Redis（RDS）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| RDS-01 | S、I | Redis 沒有密碼且可從外部連線 | 中 | 本機 compose 與 CI 的 Redis 都沒有密碼，compose 把 6379 對主機開放；正式環境設定未定 | 正式環境啟用 ACL／密碼與 TLS，只在內網；`REDIS_URL` 由 secret manager 注入；本機改綁 `127.0.0.1` | 平台／DevOps | 上線前（本機部分可延後） |
| RDS-02 | I | 把照片、landmark、token 或 email 放進 Redis | 中 | 只有速率限制計數（#35）：key 用 IP 與 `iss`＋`sub` 的 SHA-256 雜湊，值是整數，隨時間窗過期（`test_redis_keys_hold_no_raw_identifiers`）。IPv4 雜湊可被窮舉還原，但 key 最多存活一個時間窗 | Redis 只放計數與短效非敏感資料；key 用內部 UUID | 後端工程 | P1 前 |
| RDS-03 | D | Redis 不可用時，速率限制失效或全站拒絕 | 中 | **已實作（#35，機制）**：一般端點 fail-open（放行並記 warning log，只記例外類型）；`@sensitive` 端點 fail-closed 回 503（`rate_limit_unavailable`）。失敗後 `RATE_LIMIT_REDIS_RETRY_SECONDS`（預設 5 秒）內不再連 Redis，避免每個請求都等逾時（`test_redis_down_general_endpoint_fails_open`、`test_redis_down_sensitive_endpoint_fails_closed`、`test_redis_failure_backs_off`）。目前沒有正式的敏感端點 | 同意、刪帳號、上傳意圖、雲端 AI 端點實作時一律加 `@sensitive`（code review 檢查）；Redis 不可用要有告警 | 後端工程、平台／DevOps | 已完成（機制），各端點實作時維持 |

### 4.7 物件儲存（OBJ，未建置）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| OBJ-01 | I | bucket 誤設為公開或可列舉 | 高：大量照片外洩 | 未建置 | 帳號層級封鎖公開存取；bucket policy 預設拒絕；設定以程式碼管理並檢查 | 平台／DevOps | P1 前 |
| OBJ-02 | I | 簽名 URL 期限過長或外洩（log、分享、referrer） | 高 | 未建置 | PUT URL 數分鐘內失效；不發 GET URL 給用戶端；物件 key 為隨機 UUID，不含使用者資訊；proxy 與 CDN 不記錄 query string | 後端工程、平台／DevOps | P1 前 |
| OBJ-03 | T | 上傳非圖片、超大檔或惡意檔（polyglot、解壓炸彈） | 中 | 未建置 | 簽名政策限制 content-type 與 content-length；worker 檢查檔頭並重新編碼後才送供應商 | 後端工程 | P1 前 |
| OBJ-04 | I | 刪除不完整（版本控制保留舊版本、複寫） | 高 | 未建置 | 伺服器端加密（KMS）；啟用版本控制就要刪除所有版本；生命週期規則兜底刪除 | 平台／DevOps | P1 前 |
| OBJ-05 | D | 大量上傳造成儲存成本 | 中 | 未建置 | 每日上傳配額（API-06） | 後端工程 | P1 前 |

### 4.8 雲端 AI 供應商（AI，未選定）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| AI-01 | I | 供應商保留照片、拿去訓練、跨區處理或交給次處理者 | 高：違反「預設不用於訓練」 | 未選定供應商；TECHNICAL_DECISIONS 要求 provider-neutral adapter | 盡職調查（保留期、訓練用途、處理區域、次處理者清單、DPA）；選不保留、不訓練的方案；結果寫進 docs | Owner、法務、隱私負責人 | P1 前 |
| AI-02 | T | 照片內的文字造成 prompt injection，使輸出不當或洩漏系統提示詞 | 中 | 未實作 | 固定系統提示詞；輸出以 schema 驗證並限制長度；失敗時用模板文字；輸出不觸發任何權限操作；不回傳內部 prompt（API_CONVENTIONS） | 後端工程 | P1 前 |
| AI-03 | — | 輸出評論外貌、身材、年齡等敏感特徵（違反 TECHNICAL_DECISIONS §3 Scoring） | 高：產品原則與聲譽 | 未實作 | 提示詞限制、輸出過濾、人工審閱的測試集、使用者回報機制 | Owner、後端工程 | P1 前 |
| AI-04 | S、I | 供應商 API key 外洩被盜用 | 高：費用與資料 | 未實作 | 放 secret manager；最小權限金鑰；預算上限與告警；輪替程序（§8） | 平台／DevOps | P1 前 |
| AI-05 | R | 無法追溯哪個模型版本產生了哪則評論 | 中 | `photo_evaluations.model_provider`、`model_version` 與 `ai_usage_logs` 已在 schema，沒有寫入程式 | 每次呼叫都寫入模型版本與用量 | 後端工程 | P1 前 |
| AI-06 | D | 供應商故障或延遲 | 低 | 未實作 | 逾時、重試上限、用戶端可重試；不影響拍照 | 後端工程 | 可延後 |

### 4.9 Admin console（ADM，未建置）

PRODUCT_SPEC 把內容管理 CRUD 列為 P0，所以 Admin console 的控制要在它上線前就位。

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| ADM-01 | S | 管理員帳號被盜（撞庫、釣魚） | 高 | 未建置 | SSO＋MFA（必要）；不得共用帳號 | 平台／DevOps、Owner | P1 前 |
| ADM-02 | E | 管理員權限過大 | 中 | 未建置 | RBAC（檢視、編輯、發布、管理員）；發布與刪除需對應角色 | 後端工程 | P1 前 |
| ADM-03 | R | 內容變更與敏感存取沒有稽核 | 中 | 沒有稽核表；`poses` 有 `content_version`、`status` | 新增只能寫入的稽核表（操作者、動作、對象、變更摘要、request_id、時間）；查看使用者資料要記錄理由 | 後端工程 | P1 前 |
| ADM-04 | I | 管理員可以瀏覽使用者照片 | 高 | 未建置 | Admin console 預設不提供使用者照片；申訴或法遵需要時走臨時授權並稽核 | Owner | P1 前 |
| ADM-05 | T | 後台輸入的內容（描述、alt text）造成 XSS，或在 App 顯示惡意連結 | 中 | 未建置 | 後台輸出轉義與 CSP；App 以純文字顯示內容 | 後端工程 | P1 前 |
| ADM-06 | — | 未授權的示範圖上架（著作權、肖像權） | 中 | `pose_assets.license_source` 為 NOT NULL；`.gitignore` 排除照片檔（`assets/` 等例外） | 上架前授權審查流程 | 內容營運、法務 | 上線前 |
| ADM-07 | S、T | 管理端 CSRF 或跨來源呼叫 | 中 | API 沒有設定 CORS（目前也不需要） | OIDC 授權碼流程加 PKCE；CORS 白名單；cookie `SameSite` | 後端工程 | P1 前 |

### 4.10 CI 與供應鏈（SUP）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| SUP-01 | T | 被竄改的 GitHub Action 或依賴進入建置 | 高 | **部分**：所有 action 以完整 commit SHA pin；workflow 權限 `contents: read`；`uv sync --locked`；`requirements-sync` 檢查匯出一致；mobile-ci 檢查 `.fvmrc` 版本。缺口：`requirements.txt` 沒有 hash（Dockerfile 的 `pip install` 不驗 hash）；沒有 Dependabot／Renovate 設定 | `pip install --require-hashes`；啟用依賴更新工具 | 平台／DevOps | 上線前 |
| SUP-02 | I | secret 被 commit 進 repo | 高 | **部分**：`.gitignore` 排除 `.env` 與金鑰檔；`security.yml` 以 gitleaks 掃描完整歷史、PR 跑 dependency review。**但 CI 目前因帳務問題全部沒有執行**，所以這些檢查實際上沒在跑 | 恢復 Actions 帳務並確認 `main` 綠燈；可選本機 pre-commit gitleaks | Owner | P1 前 |
| SUP-03 | T | 未經審查的變更直接進 `main` | 高 | `main` 沒有分支保護（GitHub API 回 `Branch not protected`）；CODEOWNERS 為 `* @yaotony` | 開分支保護：必須 PR、必要 status check、禁止 force push 與刪除 | Owner | P1 前 |
| SUP-04 | T | 浮動映像 tag（`postgres:17`、`redis:7.4`、`python:3.12-slim`）內容被替換 | 中 | 使用 major／minor tag；TECHNICAL_DECISIONS §6 要求上線前 pin digest | 正式環境映像 pin digest | 平台／DevOps | 上線前 |
| SUP-05 | S | App 簽章金鑰外洩，或以 debug 簽章發布 | 高 | release APK 仍用 debug 簽章（BUILD_MATRIX）；iOS 未簽章；`.gitignore` 排除 `*.jks`、`*.keystore`、`*.p12`、`*.mobileprovision` | 上架金鑰放 secret manager 或 Play App Signing；不進 repo | Mobile 工程、Owner | 上線前 |
| SUP-06 | E | 容器以 root 執行，被入侵後權限過大 | 中 | **已實作**：`backend/Dockerfile` 建立 `app` 使用者並 `USER app` | 維持 | 後端工程 | 已完成 |
| SUP-07 | T | Flutter 套件被竄改 | 中 | `pubspec.lock` 已 commit（含 sha256）；沒有套件稽核工具 | 依賴更新走 PR 並檢查 changelog | Mobile 工程 | 可延後 |

### 4.11 憑證與金鑰（SEC）

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| SEC-01 | I、S | 正式環境憑證管理不當（寫在檔案、共用、不輪替） | 高 | **部分**：`Settings` 從環境變數讀取，缺必填值啟動即失敗；`.env` 不進版控；`.env.example` 只放開發值並註明不得用於正式環境；compose 的 `POSTGRES_PASSWORD` 必填（`:?`）。secret manager 未選定 | 選定 secret manager 與注入方式；訂定輪替週期與憑證清單（§8） | 平台／DevOps | P1 前 |

### 4.12 收藏與拍攝 session 同步（SYN，#39）

資料流：App（登入後）→ TLS → `/api/v1/favorites`、`/api/v1/sessions` → PostgreSQL。上傳內容只有 metadata，不含影格、照片或 landmark。

| 編號 | STRIDE | 威脅 | 影響 | 現狀 | 對應控制 | 負責 | 時程 |
|---|---|---|---|---|---|---|---|
| SYN-01 | I | session 上傳夾帶照片、關鍵點或其他影像衍生資料，或日後有人在 schema 加這類欄位 | 高：違反「影像不離開裝置」承諾 | **已實作**：`SessionCreate` 為 `extra="forbid"`，多帶 `photo`、`keypoints`、`image_url` 等一律 422；`sessions` 表只有 metadata 欄位；App 的 `CaptureSessionRecord.toJson` 只有 9 個欄位，測試鎖定（`test_session_rejects_photo_and_keypoint_fields`、`test_session_model_has_no_image_columns`、`capture_session_recorder_test.dart`） | 新增欄位的 PR 必須更新本節與 DATA_PRIVACY_SECURITY；照片走另行設計的上傳流程（§3.3），不經 `/sessions` | 後端工程、Mobile 工程 | 已完成（持續維持） |
| SYN-02 | I | 換帳號後，前一個帳號的收藏或未送出的 session 被傳給新帳號 | 中 | **部分**：登出時清掉未送出的 session queue 與收藏同步狀態（`posego.sync.favoritesBase`），測試驗證換帳號不會誤刪或送出前一個帳號的 session。**本機收藏快取在登出後仍保留**，下一個登入的帳號會把它合併上傳 | 接上登入 UI 時決定登出是否清空本機收藏；共用裝置情境另評估 | Mobile 工程、Owner | 接 OIDC 登入 UI 時 |
| SYN-03 | S、I | token 被寫進 log、shared_preferences 或原始碼 | 高 | **部分**：同步層不記錄 token；錯誤只記狀態碼與 `error.code`；token 只在記憶體（`InMemoryAuthSession`）。開發用 token 只能由 `--dart-define=POSEGO_DEV_TOKEN` 帶入，不進版控。正式 token 儲存（Keychain／Keystore）與 refresh 尚未做 | 接 OIDC 登入 UI 時用安全儲存；`POSEGO_DEV_TOKEN` 在 release build 一律忽略（`main.dart` 以 `kReleaseMode` 擋掉） | Mobile 工程 | 接 OIDC 登入 UI 時 |
| SYN-04 | D | 單一使用者大量寫入收藏或 session（資料膨脹、成本） | 中 | **部分**：每人收藏上限 500（超過回 422）；`photo_count` 0–1000、`people_count` 1–50；session 列表分頁上限 100；App 補送 queue 上限 50。session 超過保存期限會被清除（#40）。伺服器端沒有速率限制，session 沒有每人總量上限 | 依 API-06 加速率限制；評估每人上限 | 後端工程 | P1 前 |
| SYN-05 | T | 重送造成重複 session，或惡意重送覆蓋他人紀錄 | 低 | **已實作**：`(user_id, client_session_id)` 唯一鍵，重送回 200 與既有紀錄、不更新；唯一鍵含 `user_id`，不同使用者用同一個 id 互不影響（`test_session_replay_is_idempotent`、`test_same_client_session_id_from_other_user_is_separate`） | 維持 | 後端工程 | 已完成 |
| SYN-06 | I | session 的姿勢、場景、時間組合形成個人行為輪廓（去過哪種場景、何時拍照） | 中 | 屬 C1 個資；沒有位置、裝置識別或照片；僅本人可讀，沒有管理端存取；保存 `DATA_RETENTION_DAYS` 天（預設 365，暫定）；刪帳號時一併刪除（#40） | 隱私權政策揭露；owner 決定保存天數；上傳不需額外同意但 App 應在登入時說明（待法務） | 後端工程、法務、Owner | P1 前 |

## 5. DATA_PRIVACY_SECURITY 對照表

狀態：已實作／部分／未實作。「待開票」代表目前沒有對應 issue，建議在 #12（Phase 0 驗收與 Phase 1 拆票）拆出。

### 5.1 Required controls

| # | Required control | 狀態 | 依據（程式或 issue） | 對應威脅 |
|---|---|---|---|---|
| R-1 | TLS in transit；encryption at rest | 未實作 | 部署方式未定；uvicorn 以 HTTP 監聽；iOS 沿用 ATS 預設（只允許 HTTPS）是唯一相關設定。待開票 | API-09、DB-01、OBJ-04 |
| R-2 | Secrets 存在部署環境的 secret manager，絕不 commit | 部分 | 「不 commit」：`.gitignore`、`.env.example`、`settings.py` 讀環境變數、`security.yml` gitleaks（#3、#7，但 CI 目前未執行）。「secret manager」：未選定。待開票 | SEC-01、SUP-02 |
| R-3 | Admin console RBAC；特權角色 MFA | 未實作 | Admin console 未建置。API 已有 OIDC／JWT 身分驗證與預設拒絕（#27），但還沒有角色或 RBAC。待開票 | ADM-01、ADM-02、API-01 |
| R-4 | Rate limits 與濫用防護 | 部分 | 每 IP／每使用者速率限制、429＋`Retry-After`、敏感端點 Redis 故障 fail-closed（#35，`backend/app/rate_limit.py`）。上傳與雲端 AI 每日配額待端點實作 | API-06、RDS-03、OBJ-05 |
| R-5 | 管理內容變更與敏感存取的稽核軌跡 | 未實作 | 只有 request ID 與 access log 作為基礎（#4，`middleware.py`）；沒有稽核表，log 沒有操作者。待開票 | ADM-03、API-05 |
| R-6 | 保存政策與刪除流程 | 部分 | #40：帳號刪除（`DELETE /api/v1/me`）與拍攝 session 保存期限（`python -m app.retention`）已實作；照片物件、評論、`ai_usage_logs` 的保存與刪除待建置 | DB-04、DB-06、OBJ-04、CON-05 |
| R-7 | AI 供應商盡職調查（保留、訓練用途、區域、次處理者） | 未實作 | 供應商未選定（TECHNICAL_DECISIONS §2）。待開票 | AI-01 |
| R-8 | 隱私權政策與同意文字經台灣個資法與目標市場法規審閱 | 未實作 | 只有 iOS `NSCameraUsageDescription` 與 Android manifest 的說明註解；沒有隱私權政策，未經法務審閱。待開票 | CON-02 |

### 5.2 Default behavior

| # | Default behavior | 狀態 | 依據 |
|---|---|---|---|
| B-1 | 即時相機影格在裝置端處理 | 部分 | `CameraService`、`PoseEstimator` 介面要求在裝置端處理，目前是 stub（#8）；實際模型在 #10 評估 |
| B-2 | 不上傳連續影像 | 部分 | 目前沒有任何上傳程式，Android release 沒有網路權限；沒有防回歸的檢查（DEV-01） |
| B-3 | 使用者沒有明確選擇雲端功能前不上傳照片 | 部分 | 同上；`photo_records.local_only` 預設 `true`；伺服器端同意檢查未實作（CON-01） |
| B-4 | 預設不用使用者媒體訓練模型 | 未實作 | 屬政策與供應商條款（AI-01）；「產品改善資料貢獻」同意未實作 |
| B-5 | 提供刪除上傳媒體與帳號資料 | 部分 | 帳號資料可刪除（#40，App「我的 → 刪除帳號」）；上傳媒體尚未建置（DB-06、CON-05） |
| B-6 | 短效簽名 URL 與私有 bucket | 未實作 | 物件儲存未建置（OBJ-01、OBJ-02） |
| B-7 | 診斷不需要時避免記錄原始 landmark | 部分 | 後端 log 白名單不記本文（#4，`logging_config.py`、`test_log_excludes_body_token_and_trace`）；mobile 沒有 log 政策（DEV-02） |

### 5.3 Data classification 中的 log 規則

| 規則 | 狀態 | 依據 |
|---|---|---|
| 營運 log 不得含照片、access token 或不必要的個資 | 已實作（後端） | `logging_config.py` 白名單、`middleware.py` 不讀本文；`test_log_excludes_body_token_and_trace`（#4）。Mobile 未涵蓋 |

### 5.4 Consent events

| 項目 | 狀態 | 依據 |
|---|---|---|
| 記錄 purpose、policy version、timestamp、user、withdrawal | 部分 | `consent_records` 有這些欄位（Alembic 0001、`models.py` `ConsentRecord`）；沒有 API、畫面與伺服器端檢查；缺口見 §6 |
| 用途：optional cloud photo critique | 未實作 | 沒有用途代碼、同意畫面與檢查 |
| 用途：optional cloud scene analysis | 未實作 | 同上 |
| 用途：optional product-improvement data contribution（預設關閉） | 未實作 | 同上；預設值需在用戶端與伺服器端都是「未同意」 |

### 5.5 Incident response

| 項目 | 狀態 | 依據 |
|---|---|---|
| 公開上線前定義 breach triage、containment、通報決策、憑證輪替、證據保全 | 未實作（本文件 §8 為草案） | 需 Owner 指派負責人並完成第 0 步 |

## 6. 同意事件設計

### 6.1 現有 `consent_records` 的缺口

現有欄位：`id`、`user_id`（NOT NULL，`ON DELETE CASCADE`）、`purpose`（VARCHAR(80)）、`policy_version`（VARCHAR(40)）、`granted`（BOOLEAN）、`recorded_at`（預設 `now()`）、`withdrawn_at`。

| # | 缺口 | 影響 |
|---|---|---|
| G-1 | `user_id ON DELETE CASCADE`：刪帳號就刪掉同意與撤回紀錄 | 無法舉證（CON-03） |
| G-2 | `purpose` 是自由文字，沒有 CHECK 或代碼表 | 拼字錯誤會讓同意檢查失效 |
| G-3 | 沒有規定「只新增」：可以就地改 `granted`、`recorded_at` | 沒有歷史，無法舉證（CON-04） |
| G-4 | 沒有 `(user_id, purpose)` 索引，也沒有「同一用途只能有一筆有效同意」的約束 | 查詢慢，可能出現互相矛盾的有效紀錄 |
| G-5 | 沒有記錄當時顯示的條款語系與內容雜湊 | 只知道版本號，無法證明使用者看到的文字（CON-02） |
| G-6 | 沒有來源（ios／android／web）、App 版本、request_id | 無法對照事件與 log |
| G-7 | `granted=false` 與 `withdrawn_at` 的語意沒有定義 | 「明確拒絕」與「撤回」容易混用 |

### 6.2 建議的資料模型

沿用 `consent_records`，一筆紀錄代表一次決定；同意期間是 `[recorded_at, withdrawn_at)`。比另建事件表簡單，也保留 issue 要求的 purpose、policy_version、timestamp、user、withdrawn_at。**已實作（#40，migration 0004）**，與下表提案的差異：

- `purpose` 維持 VARCHAR(80)（不截斷舊資料）；CHECK 的用途清單只有伺服器端用途，App 的 `on_device_live_coach` 只存本機。
- `subject_ref` 是 `HMAC-SHA256(CONSENT_SUBJECT_KEY, users.auth_subject)`（OIDC sub），帳號刪除後拿同一個 sub 重算即可對應；金鑰在非 local 環境必填。
- #64 改成以 (issuer, sub) 識別使用者後，`subject_ref` 的公式**刻意維持只含 sub**、不加 issuer：`consent_records` 的 trigger 禁止改寫 `subject_ref`，舊紀錄無法依新公式重算，改公式會讓同一個人的新舊紀錄對不起來；而目前提供者的 sub 格式不會相撞（Google 是純數字，Apple 是 `000123.xxx.0123` 格式）。日後若加入 sub 格式可能與既有提供者相撞的提供者，要重新評估（見 `docs/adr/0001-oidc-multi-issuer.md`）。
- `source` 多一個 `legacy`，只標記 0004 之前的舊紀錄（缺語系與雜湊）；新的 CHECK 不套用在 legacy 紀錄上。
- 只新增以 trigger 強制（`consent_records_append_only`）。
- 「最低政策版本」尚未實作：目前沒有各用途最低版本的設定，有效同意不看版本。

| 欄位 | 型別 | 說明 |
|---|---|---|
| `id` | UUID PK | 沿用 |
| `user_id` | UUID，可為 NULL，FK `users(id)` | 刪帳號時的處理待 Owner 決定（§9 Q2）。建議改 `ON DELETE SET NULL` 並同時保留 `subject_ref` |
| `subject_ref` | VARCHAR(64) NOT NULL | 帳號刪除後仍可對應的假名化識別，例如以伺服器金鑰計算的 HMAC(user_id)；用來回應「某人是否曾同意」的查詢 |
| `purpose` | VARCHAR(40) NOT NULL，CHECK | `cloud_photo_critique`、`cloud_scene_analysis`、`product_improvement` 三選一；新增用途要改 migration |
| `granted` | BOOLEAN NOT NULL | `true` 同意；`false` 明確拒絕（例如產品改善預設關閉、使用者看過說明後選擇不參加） |
| `policy_version` | VARCHAR(40) NOT NULL | 沿用 |
| `policy_locale` | VARCHAR(12) NOT NULL | 顯示的條款語系，例如 `zh-TW` |
| `policy_text_sha256` | CHAR(64) NOT NULL | 顯示的條款全文雜湊；條款全文以版本號與語系另存於 repo 或內容系統 |
| `source` | VARCHAR(20) NOT NULL，CHECK | `ios`、`android`、`web` |
| `app_version` | VARCHAR(40) | 用戶端版本 |
| `request_id` | VARCHAR(128) | 對照 access log |
| `recorded_at` | TIMESTAMPTZ NOT NULL DEFAULT `now()` | 以伺服器時間為準，不採用戶端時間 |
| `withdrawn_at` | TIMESTAMPTZ | 只有 `granted=true` 的紀錄可以設定，而且只能設定一次 |

約束與索引：

- CHECK：`withdrawn_at IS NULL OR granted`；`withdrawn_at IS NULL OR withdrawn_at >= recorded_at`。
- 部分唯一索引：`(user_id, purpose) WHERE granted AND withdrawn_at IS NULL`，確保同一用途最多一筆有效同意。
- 查詢索引：`(user_id, purpose, recorded_at DESC)`。
- 只新增：執行期資料庫角色對此表只有 INSERT、SELECT，以及只能更新 `withdrawn_at` 的權限（或用 trigger 擋其他欄位的 UPDATE 與所有 DELETE）。

目前狀態：某用途的有效同意 = 該使用者該用途最新一筆 `granted=true AND withdrawn_at IS NULL`，而且 `policy_version` 不低於該用途目前要求的最低版本。

### 6.3 何時寫入

| 事件 | 寫入 |
|---|---|
| 使用者第一次開啟某個雲端功能並按同意 | 新增 `granted=true` |
| 使用者看過說明後選擇不參加（例如產品改善） | 新增 `granted=false` |
| 使用者在設定頁關閉某用途 | 對有效紀錄設定 `withdrawn_at` |
| 撤回後再次同意 | 新增一筆 `granted=true`（不重用舊紀錄） |
| 條款有實質變更、最低版本提高 | 舊同意視為失效；下次使用功能時重新取得，新增紀錄 |
| 刪除帳號 | 所有有效紀錄設定 `withdrawn_at`，再依 Q2 處理 `user_id` |
| 管理員 | 不得代替使用者新增或撤回同意 |

### 6.4 伺服器端的檢查點

1. 簽發上傳 URL 前：檢查對應用途的有效同意。
2. worker 送出供應商前：再檢查一次（使用者可能在排隊期間撤回）。
3. 撤回時：取消該用途排隊中的工作，刪除尚未處理與已處理的原始照片（保存期限依 Q3）。

## 7. 保存與刪除（提案，待 Owner 決定）

| 資料 | 建議保存期限 | 刪除方式 |
|---|---|---|
| 上傳的原始照片 | 評論完成即刪除；處理失敗最長保留 24 小時 | worker 刪除＋bucket 生命週期規則兜底 |
| 照片評論（`photo_evaluations`） | 使用者刪除或帳號刪除時 | 刪除流程 |
| 營運 log | 30 天 | log 平台保存設定 |
| `ai_usage_logs` | 依帳務與稅務需求，由法務決定 | 排程清除或去識別 |
| 同意記錄 | 依法務建議的舉證期間 | 期滿刪除 `subject_ref` 對應紀錄 |
| 資料庫備份 | 依備份週期；刪除請求在備份到期後自然失效，需在隱私權政策說明 | 備份輪替 |

## 8. 事件回應 checklist（草案）

依 DATA_PRIVACY_SECURITY「公開上線前定義 breach triage、containment、通報決策、憑證輪替、證據保全」。以下是公開上線前要定稿的草案。

### 第 0 步：事前準備（上線前完成）

- [ ] 指派事件負責人（incident commander）與代理人，寫進本文件。
- [ ] 建立聯絡清單：Owner、後端、Mobile、平台、法務、雲端與 AI 供應商的安全聯絡窗口。
- [ ] 建立憑證清單，每項寫明位置、權限範圍、輪替步驟與負責人：資料庫帳號、Redis、物件儲存金鑰、AI 供應商 API key、OIDC client secret、JWT 簽章金鑰、GitHub token、Apple／Google 簽章與商店 API 金鑰。
- [ ] 集中 log 並設定保存期限，確認事件發生時查得到 access log 與稽核紀錄。
- [ ] 準備通報範本（使用者、主管機關、商店平台）。
- [ ] 每年至少演練一次（例如假設 bucket 誤設公開）。

### 第 1 步：偵測與分級（發現後 1 小時內）

- [ ] 記錄發現時間、發現者、來源（告警、使用者回報、供應商通知）。
- [ ] 分級：
  - SEV1：C3 照片或 C1 個資確定或可能外洩（例如 bucket 公開、資料庫被存取）、正式環境憑證外洩。
  - SEV2：可能外洩但範圍可控，或服務大範圍中斷。
  - SEV3：單一使用者或沒有個資的問題。
- [ ] SEV1／SEV2 立刻通知事件負責人與 Owner，開事件紀錄（時間線）。

### 第 2 步：圍堵

- [ ] 關閉外洩途徑：bucket 改私有、撤銷簽名 URL、停用受影響的端點或功能開關（例如暫停雲端評論）。
- [ ] 停用可疑帳號與 session。
- [ ] 防止擴大：暫停對 AI 供應商的呼叫。

### 第 3 步：證據保全（在清除或重建前）

- [ ] 保存相關 log、稽核紀錄、bucket 存取紀錄、雲端稽核紀錄的唯讀副本，記錄雜湊與保存者。
- [ ] 受影響主機或容器先建立快照再重建。
- [ ] 時間線寫進事件紀錄，不在聊天工具中只留口頭紀錄。

### 第 4 步：憑證輪替

- [ ] 依第 0 步的清單，輪替所有可能外洩的憑證；不確定時一律輪替。
- [ ] JWT 簽章金鑰外洩時，同時讓所有現有 token 失效。
- [ ] 確認舊憑證已撤銷，而不只是新增新憑證。

### 第 5 步：通報決策（由法務主導）

- [ ] 判斷受影響的資料類別（C1～C5）、人數、地區。
- [ ] 台灣個人資料保護法第 12 條：個資被竊取、洩漏、竄改或其他侵害時，應查明後以適當方式通知當事人。是否另須通報主管機關、期限與對象，由法務依適用的規定確認。
- [ ] 若目標市場含歐盟，GDPR 要求在知悉後 72 小時內通報監管機關（Art. 33），並在高風險時通知當事人（Art. 34）。
- [ ] 供應商的合約通報義務（AI 供應商、雲端供應商）。
- [ ] 記錄「不通報」的決定與理由。

### 第 6 步：復原

- [ ] 修補根因並確認測試涵蓋。
- [ ] 逐步恢復功能，加強監控。

### 第 7 步：事後檢討（結案後 5 個工作天內）

- [ ] 寫事後報告：時間線、根因、影響、做得好與待改進的地方。
- [ ] 更新本文件的威脅清單與控制，並開 issue 追蹤改善項目。

## 9. 未決事項（需要 Owner 決定）

| # | 問題 | 影響 |
|---|---|---|
| Q1 | 雲端評論與場景分析是否一定要登入？沒有帳號時能否使用 | 決定 `consent_records.user_id` 能否為空，以及匿名同意怎麼記錄 |
| Q2 | 刪除帳號後同意紀錄怎麼保存：全刪、保留假名化紀錄到期滿、或保留原紀錄。#40 暫依 §6.2 建議實作「保留假名化紀錄」，保存期間未定、沒有清除排程 | §6.2 的 `user_id` 外鍵與 `subject_ref` 設計 |
| Q3 | 上傳照片與評論的保存期限（§7 的提案是否採用） | 刪除流程與 bucket 生命週期規則 |
| Q4 | 拍攝的照片存系統相簿還是 App 沙盒；沙盒照片是否排除系統備份（已決定：存沙盒並排除備份，#30、#61） | PHO-01 |
| Q5 | 雲端 AI 供應商與處理區域；是否接受資料離開台灣 | AI-01、隱私權政策 |
| Q6 | 目標市場（是否含歐盟、美國等），決定通報與同意規範 | §8 第 5 步、R-8 |
| Q7 | 部署平台與 secret manager | R-1、R-2、DB-01、SEC-01 |
| Q8 | 事件負責人與隱私負責人由誰擔任 | §0.2、§8 |
| Q9 | 何時恢復 GitHub Actions 帳務；是否在恢復前暫停合併 | SUP-02：目前所有 CI 控制都沒有執行 |
| Q10 | **Apple identity token 只有約 10 分鐘效期，App 無法在背景靜默更新**（Google 的 ID token 約 1 小時，可以靜默更新）。App 直接把 identity token 當 API 的 Bearer token，Apple 使用者約每 10 分鐘會收到一次 401。#64 只做到驗證通過，要另開票二選一：(a) 後端新增 token 交換端點，自己簽發 access／refresh token（新架構）；(b) 後端用 authorization code 向 Apple 換 refresh token（需要保管 Apple 的 .p8 金鑰） | API-01、Apple 使用者體驗 |
| Q11 | **刪除帳號時撤銷 Apple 授權**：App Store 審核規定（Guideline 5.1.1(v)）要求提供 Sign in with Apple 的 App 在使用者刪除帳號時呼叫 Apple 的 REST API 撤銷 token。需要 .p8 金鑰與 server 端保存的 refresh token，和 Q10 的 (b) 是同一套基礎；目前 `DELETE /api/v1/me` 沒有做。**上架前必須補** | 上架審核、API-01 |
| Q12 | 登入 nonce 防重放：Apple 建議登入時帶 nonce，由後端驗證就要先由後端發 nonce，可併入 Q10 的交換端點一起做；#64 未實作 | API-01 |
| Q13 | 本機開發一次只能有一個主要提供者：要在實機測 Google 登入，得把主要提供者換成 Google，開發用 token 暫時不能用。若需要兩者並存，可再加只在 `APP_ENV=local` 允許的 `OIDC_DEV_*` 設定 | 開發流程 |

## 10. 維護

下列變更的 PR 必須同時更新本文件（資料流圖、威脅清單、對照表）：

- 新增或移除跨越信任邊界的資料流（例如新的上傳、新的供應商、新的 SDK）。
- 在 Android main manifest 加 `INTERNET` 權限，或在 iOS 加 ATS 例外。
- 新增同意用途、修改 `consent_records`、修改刪除或保存流程。
- 新增 Admin console 功能或管理員權限。
- 實作本文件標為「未實作」的控制時，更新現狀欄與對照表。
