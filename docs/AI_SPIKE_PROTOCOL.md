# AI Spike 實機測試流程（owner 用）

issue #10。照這份流程在實機上跑 spike app，把 JSON 交回後填進 [AI_SPIKE_REPORT.md](AI_SPIKE_REPORT.md) 的「實測」一節。

## 預估時間

| 項目 | 時間 |
|---|---|
| 第一次準備（裝工具、下載模型、iOS 簽章設定） | 約 30–45 分鐘 |
| 每台裝置完整跑一輪（約 28 次 30 秒記錄，含換場景） | 約 60–75 分鐘 |
| 最低組合：iOS 1 台＋Android 1 台 | 約 2.5–3 小時 |
| 建議組合：iOS 2 台＋Android 3 台 | 約 6–7 小時，可分天進行 |
| 匯出 JSON、交回 | 每台約 5 分鐘 |

## 0. 需要準備的東西

- Mac（已有本 repo、Xcode、FVM；版本見 [BUILD_MATRIX.md](BUILD_MATRIX.md)）。
- Apple 開發者帳號（免費帳號也可以裝到自己的 iPhone，7 天到期）。
- Android 手機開啟「開發人員選項」與「USB 偵錯」；Mac 上有 `adb`
  （`/opt/homebrew/share/android-commandlinetools/platform-tools/adb`）。
- 三腳架（或能讓手機直立固定的東西）、捲尺、可遮下半身的椅子或桌子、一盞可調暗的燈。
- 受測者：至少 2 位，身高差 15 cm 以上（「不同身高」情境用）。
- 選用：手機測光 app（記錄 lux）、室溫計。

## 1. 取得程式與模型

```sh
cd <repo>
git fetch origin && git checkout issue-10      # 合併後改用 main
cd spike/pose_landmarker
fvm install
tool/download_models.sh full heavy             # lite 必要；full、heavy 給 1.4 節比較用
fvm flutter test                               # 確認全部通過
```

## 2. 安裝到手機（一律 release build）

debug build 的數據不能用（app 上方會出現紅色警告）。

### Android

```sh
fvm flutter build apk --release
adb devices                                     # 確認看得到手機
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

只測 64 位元手機時可加 `--target-platform android-arm64`，APK 會小很多，不影響量測。

### iOS

1. `open ios/Runner.xcworkspace`，選 Runner target → Signing & Capabilities → Team 選自己的帳號。
   如果 Bundle Identifier `tw.posego.spike.posegoPoseSpike` 被占用，改成自己的（例如加上名字縮寫）。
2. iPhone 接上 Mac，在 Mac 執行：
   ```sh
   fvm flutter devices                          # 找到 iPhone 的 id
   fvm flutter run --release -d <iPhone id>
   ```
3. 第一次要在 iPhone「設定 → 一般 → VPN 與裝置管理」信任開發者。
4. 裝好後可以拔線，直接從桌面開「PoseGo Spike」。

## 3. 每次開始測試前

1. **開飛航模式，並確認 Wi-Fi、行動數據都關閉**。MediaPipe runtime 會把使用量 metrics 傳給 Google（不含影像），
   iOS 無法從 app 內阻擋，所以測試期間手機不能連網。（Android release build 本身沒有網路權限，仍請一併開飛航模式。）
2. 拔掉充電線，電量 50% 以上；關閉省電模式／低耗電模式。
3. 螢幕亮度固定（關自動亮度，約 50%），螢幕自動鎖定設為「永不」或 5 分鐘以上。
4. 關掉其他 app。手機靜置 5 分鐘讓它冷卻（JSON 的熱狀態起點應是 iOS `nominal`／Android `none`）。
5. 第一次開 app 要允許相機權限。

## 4. 架設

- 手機直立放在三腳架上，鏡頭高度約在受測者腰部（約 100 cm），鏡頭朝前、不要上下傾斜。
- 用**後鏡頭**（app 預設）。前鏡頭只做參考，不列入報告。
- 受測者正面朝向鏡頭，從頭到腳都在畫面內。
- app 設定：模型 `lite`、運算 `CPU`、「按下後倒數 5 秒才開始」打開（一個人測試時按下後有時間走到定位）。
- 參考姿勢選「雙手叉腰」，受測者在記錄的 30 秒內維持雙手叉腰（可自然小幅晃動）。

## 5. 每個情境怎麼做

每個情境都是：**在 app 選情境 → 按「記錄 30 秒」→ 倒數 5 秒內走到定位 → 維持姿勢直到進度條跑完 → 出現「已存…」提示**。
同一情境記錄 **3 次**，每次之間回到手機前確認畫面正常即可，不用重開 app。

| 情境（app 選單） | 距離（腳尖到鏡頭） | 光線 | 怎麼站 | 次數 |
|---|---|---|---|---|
| 正常光線 | 2 m | 室內一般照明或白天窗邊散射光，不要逆光 | 正面、雙手叉腰 | 3 |
| 低光 | 2 m | 關掉主燈，只留一盞小燈或走廊光（有測光 app 就記下 lux，建議 10–50 lux） | 正面、雙手叉腰 | 3 |
| 部分遮擋 | 2 m | 正常光線 | 站在椅子或桌子後方，膝蓋以下被擋住，雙手叉腰 | 3 |
| 遠距離 3m | 3 m（用捲尺量） | 正常光線 | 正面、雙手叉腰 | 3 |
| 不同身高 | 2 m | 正常光線 | 受測者 A、B 各做 3 次；開始前在「受測者身高」欄位填各自身高（公分） | 每人 3 |

腳架位置與高度在整輪測試中都不要動。

## 6. 額外的比較（只在正常光線、2 m 做）

### 6.1 模型與運算方式（報告 1.4 節）

參考姿勢「雙手叉腰」，各記錄 1 次：

| 模型 | 運算 |
|---|---|
| lite | GPU |
| full | CPU |
| full | GPU |
| heavy | CPU |
| heavy | GPU |

（lite／CPU 用第 5 節正常光線的資料。）切換模型或運算後畫面會重新啟動相機，等 HUD 出現 FPS 再記錄。
HUD 若顯示「（GPU 退回 CPU）」代表這台不支援 GPU，照樣記錄，JSON 會寫明原因。

### 6.2 兩種比對方式（報告 1.5 節）

模型 lite、CPU、參考姿勢「雙手叉腰」，各記錄 1 次：

1. 照參考姿勢做（雙手叉腰）——可直接用第 5 節正常光線的資料。
2. 做別的姿勢：雙手側平舉（T 字），參考姿勢**仍選「雙手叉腰」**。
3. 照參考姿勢做，但把手機在腳架上故意歪約 15 度。

### 6.3 連續 10 分鐘（報告 1.6 節）

模型 lite、CPU，手機冷卻後開 app 讓它持續偵測（受測者可以離開，畫面會顯示「未偵測到人」也沒關係；
但第 0、5、10 分鐘記錄時受測者要站回定位做雙手叉腰）。第 0、5、10 分鐘各按一次「記錄 30 秒」。
過程中不要切到其他 app（切出去會停止相機）。

### 每台裝置的記錄次數

5 個情境 × 3 次（不同身高是 2 人 × 3 次，共 6 次）= 18 次；6.1 有 5 次；6.2 有 2 次；6.3 有 3 次；合計約 **28 次**。

## 7. 匯出 JSON 並交回

1. app 右上角「分享」圖示會把這台手機所有記錄一次分享出去：
   - iOS：AirDrop 到 Mac，或「儲存到檔案」。iOS 也可以在「檔案」App →「我的 iPhone」→「PoseGo Spike」→ `spike_reports` 找到。
   - Android：用分享面板傳到雲端硬碟、Nearby Share 或 Email 給自己（release build 無法用 `adb` 讀 app 私有目錄）。
   - 分享時才需要暫時關閉飛航模式；**分享完成後才開網路**，不要在 app 偵測中開網路。
2. 在 Mac 上把每台手機的 JSON 放進一個資料夾，資料夾名稱用報告的裝置代號加商品名，例如 `I1_iPhone15/`、`A1_Pixel8a/`。
3. 壓成 zip，在 issue #10 留言附上 zip，並寫上：
   - 每台裝置的代號、商品名、約略價位帶；
   - 測試地點的光線描述（有 lux 就附上）、室溫；
   - 任何異常（當機、畫面卡住、骨架明顯錯位）。
4. 之後由 agent 依 zip 內容填寫 [AI_SPIKE_REPORT.md](AI_SPIKE_REPORT.md) 的表格，或 owner 自行照報告 1.1 節的欄位對照填寫。

JSON 內容：裝置型號與 OS、app 設定、FPS／延遲／信心值等統計、熱狀態、電量、本程序 CPU 時間、選填的受測者身高。
**沒有影像，也沒有原始 landmark 座標**（`privacy` 欄位會寫明）。

## 8. 常見問題

| 狀況 | 處理 |
|---|---|
| 畫面一直轉圈或顯示相機錯誤 | 按「重試」；仍不行就到系統設定確認相機權限。按畫面底部「MediaPipe 自我檢查（不用相機）」，若顯示「找到 0 人（合成灰圖，預期 0）」代表 MediaPipe 本身正常，問題在相機 |
| 選 full／heavy 出現「找不到 assets/models/…」 | 回到 Mac 執行 `tool/download_models.sh full heavy`，重新建置安裝 |
| HUD 顯示「（GPU 退回 CPU）」 | 正常，這台不支援 GPU，照樣記錄 |
| 骨架和人有點錯開 | 部分 Android 裝置預覽與分析畫面長寬比不同，只影響疊圖顯示，不影響數據 |
| 記錄中切到別的 app | 該次記錄作廢，回來後重新記錄 |
| app 上方出現紅色「Debug build」 | 裝錯版本，請照第 2 節用 release 重新安裝 |
