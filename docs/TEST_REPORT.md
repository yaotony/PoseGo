# 姿拍 PoseGo 測試報告與功能說明

| 項目 | 內容 |
|---|---|
| 日期 | 2026-12-26 |
| 版本 | `main` @ `284bcdf141043c30722af507595f30a2b7803462`（`284bcdf`，拍照寫入 EXIF 含 GPS） |
| 測試環境 | macOS（Apple Silicon）、uv、FVM＋Flutter 3.47.6、Docker（testcontainers `postgres:17`）、iOS 模擬器「PoseGo iPhone 16e」（iOS 26.4） |
| 範圍 | 後端、OpenAPI 合約、Flutter App、CI 狀態；App 各畫面功能與截圖 |

所有指令都在本機執行，輸出為實際結果。截圖由 `mobile/integration_test/screenshots_test.dart` 在模擬器上自動走過每個畫面擷取，可重跑（見第五節）。

## 一、測試結果總表

| 項目 | 指令 | 結果 | 實際數字與關鍵輸出 |
|---|---|---|---|
| 後端 ruff check | `uv run ruff check .` | 通過 | `All checks passed!` |
| 後端 ruff format | `uv run ruff format --check .` | 通過 | `51 files already formatted` |
| 後端 mypy | `uv run mypy app scripts` | 通過 | `Success: no issues found in 35 source files` |
| 後端 pytest | `uv run pytest -q` | 通過 | `229 passed, 1 warning in 29.44s`（PostgreSQL 由 testcontainers 實際啟動，含 migration 與 seed） |
| OpenAPI | `make openapi` | 通過 | Redocly 驗證通過；`check_openapi.py`：`OpenAPI 合約與程式一致。` |
| Flutter format | `fvm dart format --output=none --set-exit-if-changed .` | 通過 | `Formatted 169 files (0 changed)` |
| Flutter analyze | `fvm flutter analyze --fatal-infos --fatal-warnings` | 通過 | `No issues found!` |
| Flutter test | `fvm flutter test` | 通過 | `+438: All tests passed!` |
| 截圖走訪 | `fvm flutter drive …screenshots_test.dart` | 通過 | `All tests passed.`，產生 20 張截圖 |
| CI（GitHub Actions） | `gh run list --branch main` | 通過 | `284bcdf` 的 `mobile-ci`（analyze-test、build-android、build-ios）與 `Security`（gitleaks、dependency review）皆 `success`；Backend CI 在後端有變更時執行，最近一次亦 `success` |

小結：本機與 CI 全部通過。Repo 於 2026-12-26 改為公開，GitHub Actions 額度問題解除（原 #28 的 CI 部分已解決，分支保護仍待 owner）。

## 二、功能說明與截圖

截圖來自 iOS 模擬器上的實際 App（390×844），示範照為 AI 合成。模擬器沒有相機與定位，拍攝畫面的預覽為黑色並顯示「相機打不開」，這是模擬器限制，實機會正常開啟相機。

底部分頁列五項：首頁、圖鑑、拍攝（中央紅色相機鈕）、收藏、我的。

### 1. 首頁與篩選

![首頁](screenshots/home.png)

- 標題正下方是黃色貼紙「構圖怎麼拍才好看」，第一屏就看得到，點了進構圖指南（#75）。
- 「最近看過」列出最近開過的姿勢。
- 人數（不限／1 人・女生／1 人・男生／2 人／3 人以上）與場景（8 個）兩列篩選，下面是該組合的姿勢貼紙堆，「看全部 N 式」進圖鑑。

![首頁切到 1 人・男生](screenshots/home-filter.png)

- 切到「1 人・男生」只顯示男生姿勢（#51）。

### 2. 構圖指南（#66、#77）

![指南開頭](screenshots/guide-top.png)

- 七段：先決定主角、景別與裁切位置、八種構圖法、相機高低角度、衣服和場景的顏色、常見錯誤、直拍還是橫拍。每條技巧下方都有範例圖，共 58 張，全部由示範照裁切或疊線產生。

![景別](screenshots/guide-framing.png)

- 六個景別用同一張全身照裁成特寫、半身、七分、九分、全身，環境人像另挑一張。

![不要切在關節](screenshots/guide-joints.png)

- 「✗ 避免／✓ 這樣拍」對照：下緣切在膝蓋或腳踝（紅線）對比切在大腿中段或小腿中段（綠線）。

![八種構圖法](screenshots/guide-rules.png)

- 三分法疊九宮格、水平線放上三分之一；前景、對稱、框架、中心、引導線、大場景各有示範照。

![相機高低角度](screenshots/guide-angle.png)

- 仰拍、平拍、俯拍各附示範照與搭配比例的說明。

![常見錯誤](screenshots/guide-mistakes.png)

- 切到關節、頭頂長東西、水平歪掉、腳下留太多：每條 2 到 3 組「修正前／修正後」，素材來自示範照審核（#68、#73）重產前後的照片。

### 3. 姿勢圖鑑

![圖鑑](screenshots/gallery.png)

- 搜尋列、三列篩選（人數、場景、難度），依場景分組；每組先顯示 4 式，「看全部」展開該場景全部。
- 320 式示範照全部到齊，不再有缺圖佔位。

### 4. 姿勢詳情（#81）

![詳情上半](screenshots/pose-detail.png)

- 示範照大圖、姿勢名、規格標籤（場景、人數、難度、全身／半身）、AI 合成聲明。

![身體怎麼擺](screenshots/pose-detail-body.png)

- 示範照疊黃色骨架（MediaPipe 關鍵點，320 張皆有），頭、肩、手、腰、腿每段文字旁是該部位的局部放大。

![構圖提示](screenshots/pose-detail-framing.png)

- 示範照疊九宮格、建議的畫面下緣（虛線）與水平線位置（實線），圖例附相機高度；下方是該姿勢的構圖文案與依全身／半身的裁切提醒，右下角連結進構圖指南。

![詳情下半](screenshots/pose-detail-bottom.png)

- 安全注意段落；底部紅色主要動作「用這個姿勢拍」直接進拍攝畫面（#79 已取消三步教學）。

### 5. 腳架拍攝（#83、#85、#86、#87）

![拍攝畫面](screenshots/capture-session.png)

- 上方姿勢名牌、構圖提示（「把臉放到任一個圓圈上」）、右上倒數秒數貼紙。
- 預覽上疊構圖輔助線：預設「自動」依姿勢挑模式（海邊回眸→三分法：九宮格加四個交點虛線圓）。實機上臉靠近交點時圓圈變實線、提示變「✓ 臉在交點上」並震動。
- 底部「構圖」切換列：自動、關、三分法、黃金螺旋、對角線、引導線、框中框、中心對稱；選擇會記住。
- 控制列只有一列：拍攝設定（齒輪）、快門、換鏡頭。
- 點預覽任一處可對焦與測光，出現黃色對焦框與右側亮度滑桿（模擬器沒有相機，截圖中看不到）。

![黃金螺旋](screenshots/capture-spiral.png)

- 黃金螺旋模式多一顆「翻轉」鍵可換方向。

![框中框](screenshots/capture-frame.png)

![引導線](screenshots/capture-leading.png)

![拍攝設定](screenshots/capture-settings.png)

- 齒輪打開底部面板：倒數（關／3／5／10 秒）、連拍（1／3／5 張）、穩定後自動倒數開關（不能用時顯示原因，模擬器上為「這個姿勢還沒有可比對的標準」）。
- 快門：倒數設「關」直接拍；否則按下開始倒數，倒數中再按立刻拍。

![拍攝位置詢問](screenshots/capture-gps-prompt.png)

- 第一次按快門先問一次「要把拍攝位置寫進照片嗎？」。同意後才向系統要定位權限，把 GPS 寫進照片檔的 EXIF（和 iPhone 相機一樣）；位置只存在照片裡，不上傳。「先不要」則只寫時間與軟體名稱。

### 6. 收藏與我的

![收藏](screenshots/favorites.png)

- 收藏的姿勢列在這裡；空狀態引導去圖鑑。

![我的](screenshots/me.png)

- 構圖指南入口、姿勢資料來源開關（預設本機目錄，可改讀 API）、隱私同意狀態。

![我的：同意項目](screenshots/me-consents.png)

- 三項同意各自獨立、預設關閉並顯示決定時間與政策版本：即時姿勢教練（裝置端 MediaPipe）、雲端照片分析（功能未上線，只記錄選擇）、照片寫入拍攝位置（#87）。
- 無障礙設定（語音提示、觸覺回饋、大字模式）、清除本機照片、AI 與授權說明、版本、刪除帳號。

## 三、示範照進度

- 姿勢目錄 320 式（8 場景 × 男女各 20 式），示範照 **320／320 張**到齊，全部為 AI 合成（Gemini），上架前必須換成原創或合法授權的真人照。
- 全部 320 張依構圖指南逐張審核（#68、#73，報告在 `docs/POSE_PHOTO_AUDIT.md`）：第一批 169 張 16 張不通過、第二批 151 張 11 張不通過，皆以更新後的提示詞重產至通過；「窗邊側光」改描述後保留。
- 320 張皆有 MediaPipe 關鍵點（`mobile/assets/poses/landmarks.json`），供詳情頁骨架疊圖與局部放大。

## 四、已知限制與待辦

- **模擬器無相機與定位**：相機預覽、手點對焦、亮度滑桿、臉在交點的回饋、GPS 寫入都需實機驗證。待實機確認：前鏡頭對焦點座標是否需鏡像、native_exif 的 GPS 寫入後 iOS「照片」是否顯示地點。
- **main 分支保護未設定**（#28，需 owner）。
- **AI spike 沒有實機數據**（#10，ready-for-human）。
- **MediaPipe 使用量 metrics**：runtime 會把使用量 metrics（task 種類、延遲、app 與 OS 版本）傳給 Google，套件無法關閉；影像仍只在裝置上處理。已在同意流程揭露。
- **2 人以上沒有資料**：首頁與圖鑑選 2 人、3 人以上顯示空狀態。
- **腳架教學畫面**仍在程式裡（`/capture/onboarding`）但不在主流程，之後可從「我的」放入口。
- **Google 登入（OIDC）**待做（#64）。

## 五、如何自行驗證

後端：

```bash
cd backend
uv sync
uv run ruff check . && uv run ruff format --check . && uv run mypy app scripts
uv run pytest -q        # 需要 Docker（testcontainers 啟動 postgres:17）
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

重新產生本報告的截圖（模擬器或實機皆可，存到 `docs/screenshots/`，產出為 3x，可再縮圖）：

```bash
cd mobile
fvm flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshots_test.dart -d <device id>
```

CI 狀態：`gh run list --branch main --limit 5`。
