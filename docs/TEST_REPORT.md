# 姿拍 PoseGo 測試報告與功能說明

| 項目 | 內容 |
|---|---|
| 日期 | 2026-12-25 |
| 版本 | `main` @ `d0e7d59b7d5d71ca7d2b25ef9e4a35248e516d9d`（`d0e7d59`，城市與花園 82 張合成示範照） |
| 測試環境 | macOS（Apple Silicon）、uv、FVM＋Flutter 3.47.6、Docker（testcontainers `postgres:17`）、iOS 模擬器「PoseGo iPhone 16e」（iOS 26.4） |
| 範圍 | 後端、OpenAPI 合約、Flutter App、AI spike、CI 狀態；App 各畫面功能與截圖 |

所有指令都在本機執行，輸出為實際結果。

## 一、測試結果總表

| 項目 | 指令 | 結果 | 實際數字與關鍵輸出 |
|---|---|---|---|
| 後端 ruff check | `uv run ruff check .` | 通過 | `All checks passed!` |
| 後端 ruff format | `uv run ruff format --check .` | 通過 | `23 files already formatted` |
| 後端 mypy | `uv run mypy app scripts` | 通過 | `Success: no issues found in 17 source files` |
| 後端 pytest | `uv run pytest -q -rs` | 通過 | `29 passed, 1 warning in 9.65s`，無 `SKIPPED`（PostgreSQL 測試由 testcontainers 實際啟動，含 migration 與 seed） |
| OpenAPI | `make openapi` | 通過 | Redocly：`Your API description is valid.`；`check_openapi.py`：`OpenAPI 合約與程式一致。` |
| Flutter format | `fvm dart format --output=none --set-exit-if-changed .` | 通過 | `Formatted 70 files (0 changed)` |
| Flutter analyze | `fvm flutter analyze --fatal-infos --fatal-warnings` | 通過 | `No issues found!` |
| Flutter test | `fvm flutter test` | 通過 | `+75: All tests passed!`（含 320 個姿勢都能開啟詳情、320 式都在圖鑑裡） |
| Spike analyze | `fvm flutter analyze`（`spike/pose_landmarker/`） | 通過 | `No issues found!` |
| Spike test | `fvm flutter test`（同上） | 通過 | `+32: All tests passed!` |
| CI（GitHub Actions） | `gh run list --limit 5` | **未實際執行** | 最近 5 筆 `mobile-ci`、`Security` 全部 `failure`，原因是帳號計費：`The job was not started because recent account payments have failed or your spending limit needs to be increased.`，沒有任何 job 真正跑過 |

小結：本機所有檢查皆通過；CI 因帳務問題尚未驗證（見第四節）。

## 二、功能說明與截圖

截圖來自 iOS 模擬器上的實際 App（390×844，縮圖），內容為 AI 合成示範照。App 的資料目前是內建的假資料，不連後端。

底部分頁列有五項：首頁、圖鑑、拍攝（中央紅色相機鈕）、收藏、我的。

### 1. 首頁與篩選

![首頁預設](screenshots/home.png)

- 功能：「今天去哪裡？撕一張姿勢貼紙」。顯示四張交錯旋轉的姿勢貼紙，上方有人數與場景兩列篩選（單選、可橫向捲動）。預設為「1 人・女生」＋「海邊」，下方「看全部 N 式」進圖鑑。
- 操作：點篩選 chip 切換；點貼紙進姿勢詳情；點「看全部」進圖鑑（沿用同一份篩選）。
- 人數選項：不限人數、1 人・女生、1 人・男生、2 人、3 人以上；場景 8 個（海邊、山、城市、花園、咖啡廳、地標、室內、其他）。
- 狀態：**已完成**（資料為內建示範資料；2 人、3 人以上目前沒有姿勢，顯示空狀態）。

![首頁 1 人・男生](screenshots/home-male.png)

- 切到「1 人・男生」後只出現男生姿勢，標題顯示「海邊・男生 20 式」（#50 已修正此前仍顯示女生的問題）。

### 2. 姿勢圖鑑

![圖鑑預設](screenshots/gallery.png)

- 功能：依場景分區，每區預設顯示 4 式，頂部有人數、場景、難度三列篩選，與首頁共用同一份篩選。
- 資料量：8 場景 × 男女各 20 式，共 320 式。

![圖鑑全部場景](screenshots/gallery-all-scenes.png)

- 場景選「全部場景」後各場景依序排列。

![圖鑑展開某場景](screenshots/gallery-expanded.png)

- 按「看全部 20 式」展開該場景（此例為海邊・男生 20 式），再按「收合」回到 4 式。

![圖鑑缺圖佔位](screenshots/gallery-placeholder.png)

- 尚未有示範照的姿勢顯示「示範照準備中」與骨架佔位，不會崩潰（見第三節）。
- 狀態：**已完成**（搜尋、風格與相機角度篩選見 #33，未做）。

### 3. 姿勢詳情

![詳情上半](screenshots/pose-detail.png)

- 功能：大張示範照（標示為 AI 合成）、難度與人數性別、場景標籤、姓名。底部固定「用這個姿勢拍」按鈕。

![詳情四段說明](screenshots/pose-detail-sections.png)

- 四段說明：BODY 身體怎麼擺（頭、肩、手、腰、腿與骨架示意）、CAMERA 相機擺位、FRAMING 構圖提示、SAFETY 安全注意。

![詳情下半](screenshots/pose-detail-bottom.png)

- 操作：上下捲動閱讀；按「用這個姿勢拍」進拍攝流程並帶入該姿勢。
- 狀態：**已完成**（內容為內建文案，320 式皆能開啟）。

### 4. 腳架拍攝流程

流程：按「用這個姿勢拍」或中央相機鈕 → onboarding 三步 →（相機未允許時）權限說明 → 拍攝畫面。走完 onboarding 後下次直接進拍攝畫面（目前只記在記憶體，重開 App 會重來）。

![onboarding 第 1 步](screenshots/capture-onboarding.png)

- onboarding 共三步：「架好腳架」「放上手機」「走進畫面」。操作：「下一步」「上一步」，最後一步完成後進權限說明或拍攝畫面。

![onboarding 第 2 步](screenshots/capture-onboarding-2.png)

![onboarding 第 3 步](screenshots/capture-onboarding-3.png)

![相機權限說明](screenshots/capture-permission.png)

- 權限說明：說明為何需要相機（取景、手機端姿勢辨識、畫面不上傳），按「允許相機」才會觸發系統權限請求；拒絕後提供「重試」與「前往設定」。
- 狀態：流程與權限請求**已完成**；實際相機尚未接上。

![腳架拍攝畫面](screenshots/capture-session.png)

- 拍攝畫面包含：姿勢名牌（此例「海邊回眸・腳架模式」）、右上倒數數字、骨架參考線、即時提示氣泡（紅色「左肩再放低一點」、綠色「全身都在框裡了」）、計時器 3／5／10 秒、快門鈕、前後鏡頭切換、「穩定後自動倒數」開關。
- 狀態：**示意（靜態 UI）**。預覽畫面是一張海邊示範照，不接相機；倒數、提示、快門、開關都不會真的作用。此截圖用「已允許相機」的假權限啟動，因為模擬器目前的權限狀態為未允許。

### 5. 收藏與我的

![收藏空狀態](screenshots/favorites.png)

- 收藏：目前只有空狀態「還沒有收藏的姿勢」。狀態：**待開發**（#32 本機收藏、#39 同步）。

![我的空狀態](screenshots/me.png)

- 我的：目前為骨架畫面。狀態：**待開發**（#37 隱私同意、無障礙設定、關於；#64 Google 登入）。

## 三、示範照進度

- 姿勢目錄 320 式（8 場景 × 男女各 20 式），已有示範照 **168 張**（`find assets/poses -name '*.png' | wc -l`；App 內 `mobile/assets/poses/` 有 168 張縮圖與 168 張 3x 原圖）。
- 全部為 AI 合成（Gemini），不是真人實拍；上架前必須換成原創或合法授權的真人照。
- 各場景進度（比對 `pose_catalog.dart` 的 320 個 slug 與 `mobile/assets/poses/` 實際檔案）：

| 場景 | 已有 | 缺 |
|---|---|---|
| 海邊 | 40／40 | 0 |
| 山 | 40／40 | 0 |
| 城市 | 40／40 | 0 |
| 花園 | 32／40 | 8 |
| 咖啡廳 | 4／40 | 36 |
| 地標 | 4／40 | 36 |
| 室內 | 4／40 | 36 |
| 其他 | 4／40 | 36 |

- 實際缺哪幾張，可用 `python3 mobile/tool/poses/sync_pose_assets.py` 列出缺圖 slug。
- 缺圖時 App 顯示貼紙填色的骨架佔位（見 gallery-placeholder 截圖）。

## 四、已知限制與待辦

- **相機與 AI 未接**：`CameraService`、`PoseEstimator` 都是 stub，拍攝畫面為靜態示意。待辦：#26 相機服務與權限流程、#31 MediaPipe 正式導入（含 Android minSdk 28）、#36 姿勢比對與即時教練、#30 倒數／連拍／手動快門／本機儲存、#38 姿勢穩定後自動倒數。
- **CI 未跑**：GitHub 帳號計費問題，全部 workflow 從未實際執行。本機已用相同指令驗證通過。待辦：#28 恢復 CI。
- **main 分支保護未設定**（#28，需 owner）。
- **AI spike 沒有實機數據**：`docs/AI_SPIKE_REPORT.md` 為草稿，iOS 與 Android 各至少 1 台實機量測待 owner 執行（#10，ready-for-human）。
- **MediaPipe 使用量 metrics 的隱私問題**：runtime 會把使用量 metrics（task 種類、延遲、輸入數量、app ID 與版本、OS 版本）傳給 Google，套件無法關閉；影像仍只在裝置上處理。需在隱私說明與同意流程中揭露（#60 裝置端姿勢辨識同意、#40 同意紀錄 API）。
- **2 人以上沒有資料**：首頁與圖鑑選 2 人、3 人以上顯示空狀態。
- **示範照不足**：152 式缺圖；示範照全為 AI 合成。
- **後端尚未接 App**：App 用內建假資料；圖鑑 API（#34）、收藏與 session 同步（#39）、OIDC／JWT（#27）、速率限制（#35）待做。
- **onboarding 完成狀態**只存在記憶體，重開 App 會重來。
- **私有目錄照片**排除 iCloud 與 Android 備份尚未做（#61）。
- **模擬器權限**：本次截圖時，模擬器上 `permission_handler` 回報相機為未允許，所以拍攝畫面截圖改用假權限啟動；這是截圖方式的限制，非 App 缺陷的結論。

## 五、如何自行驗證

後端：

```bash
cd backend
uv sync
uv run ruff check . && uv run ruff format --check . && uv run mypy app scripts
uv run pytest -q -rs        # 需要 Docker（testcontainers 啟動 postgres:17）
```

OpenAPI（在 repo 根目錄）：

```bash
make openapi
```

Flutter App 測試：

```bash
cd mobile
fvm install && fvm flutter pub get
fvm dart format --output=none --set-exit-if-changed .
fvm flutter analyze --fatal-infos --fatal-warnings
fvm flutter test
```

在模擬器或實機跑 App：

```bash
cd mobile
fvm flutter devices
fvm flutter run -d <device id>
```

AI spike：

```bash
cd spike/pose_landmarker
fvm flutter pub get && fvm flutter analyze && fvm flutter test
```

CI 狀態：`gh run list --limit 5`。
