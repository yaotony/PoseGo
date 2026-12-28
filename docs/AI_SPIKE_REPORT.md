# AI 可行性 Spike 報告：MediaPipe Pose Landmarker

- issue：#10（Phase 0 P0-05）
- 狀態：**草稿。文件查證、spike 程式與範本已完成；實機數據待 owner 填入**
- 文件查證日期：2026-12-25
- spike 程式：[`spike/pose_landmarker/`](../spike/pose_landmarker/README.md)
- 實機測試步驟：[AI_SPIKE_PROTOCOL.md](AI_SPIKE_PROTOCOL.md)

本報告分四節：**實測**、**未測**、**限制**、**建議**。截至 2026-12-25，報告裡沒有任何實機量測數字；
「建議」中的門檻全部是待驗證假設。

## 目前已知的重點（尚未經實測確認）

1. **Google 已經有官方 Flutter 套件**。與 issue 與 TECHNICAL_DECISIONS 第 2 節「需確認官方行動 SDK」的預期不同：
   Google 官方文件的 Pose Landmarker 指南把 Flutter 列為支援平台，套件是 `mediapipe_vision`
   （pub.dev 發布者 `google.dev`，Apache-2.0）。spike 直接採用這個套件，不需要自己寫 platform channel。
2. 這個套件很新：2026-11-05 才首次發布，六週內出了 12 個版本，目前是 0.7.0（2026-12-17），仍屬 0.x。
3. **MediaPipe runtime 會把使用量 metrics 傳給 Google**（task 種類、延遲、輸入數量、app ID 與版本、OS 版本；
   不含影像），套件無法關閉。這不違反「影像不出裝置」，但與 DATA_PRIVACY_SECURITY 的同意與告知要求有關，
   需要 owner 決定（見「限制」與「建議」）。
4. 套件要求 Android 9（API 28）以上；目前 `mobile/` 的 minSdk 是 24，正式導入時要調高。
5. 單元測試顯示兩種比對方法的取捨：角度比對不受平移、縮放、手機歪斜、身材比例影響，但分不出肢體的相對位置；
   距離比對分得出位置，但手機歪斜或身材比例不同會扣分。

---

## 1. 實測

> 本節只有表格範本與填寫說明。**所有數據欄位都是「待 owner 實機填入」**，agent 沒有、也不會填入任何數字。
> 數據來源是 spike app「記錄 30 秒」產生的 JSON（每次記錄一個檔案），收集方式見
> [AI_SPIKE_PROTOCOL.md](AI_SPIKE_PROTOCOL.md)。

### 1.1 填寫說明

- 每一列對應一個 JSON 檔，最後一欄填檔名，方便回查。
- 同一裝置、同一情境記錄 3 次時，表格填 3 次的**中位數**，另把 3 個檔名都列在最後一欄。
- 欄位對照（JSON 路徑）：

| 表格欄位 | JSON 路徑 | 說明 |
|---|---|---|
| 裝置型號 | `device.model`（Android 另有 `device.manufacturer`、`device.socModel`） | iOS 是型號代碼，例如 `iPhone15,2`，請另外寫出商品名 |
| OS | `device.osVersion` | |
| 模型／運算 | `config.model`、`config.delegateActive` | `delegateFallbackReason` 有值代表 GPU 退回 CPU |
| FPS p50／最低 | `fps.p50`、`fps.min` | 30 秒內每秒處理完的畫面數 |
| 延遲 p50／p95（ms） | `latencyMs.p50`、`latencyMs.p95` | 端到端：相機畫面送進 app → landmark 回來 |
| 轉換 p50（ms） | `conversionMs.p50` | Android 的 YUV→RGBA（Dart 執行），iOS 只是複製 |
| 偵測率 | `frames.detectionRate` | 處理過的畫面中偵測到人的比例 |
| 信心值 | `confidence.meanKeyBodyLandmarks.mean` | 12 個主要關節 visibility 的平均（只算偵測到人的畫面） |
| 掉幀 | `frames.droppedFrames` ／ `frames.cameraFrames` | MediaPipe 忙碌時丟掉的相機畫面 |
| 熱狀態 起→迄 | `thermal.start` → `thermal.end` | iOS：nominal／fair／serious／critical；Android：none／light／moderate／severe／… |
| CPU | `cpu.avgPercentOfOneCore` | 本程序 CPU 時間除以經過時間；200 代表平均用掉 2 個核心 |
| 電量 起→迄 | `battery.startLevel` → `battery.endLevel` | 30 秒通常看不出變化，主要看長時間測試 |
| 角度／距離分數 p50 | `matching.jointAngleScore.p50`、`matching.landmarkDistanceScore.p50` | 對 `config.referencePose` 的分數 |
| build | `app.buildMode` | 必須是 `release`，否則該筆作廢 |

### 1.2 測試裝置

| 代號 | 平台 | 商品名 | 型號（`device.model`） | OS | 晶片／SoC | 約略價位帶 | 備註 |
|---|---|---|---|---|---|---|---|
| I1 | iOS | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | |
| I2 | iOS | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | |
| A1 | Android | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | |
| A2 | Android | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | |
| A3 | Android | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | |

### 1.3 五種情境（lite 模型、CPU、後鏡頭）

每台裝置複製一份這張表。

| 裝置 | 情境 | FPS p50 | FPS 最低 | 延遲 p50 | 延遲 p95 | 轉換 p50 | 偵測率 | 信心值 | 熱狀態 起→迄 | CPU % | JSON 檔名 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| I1 | 正常光線 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 低光 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 部分遮擋 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 遠距離 3m | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 不同身高（身高 ___ cm） | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 不同身高（身高 ___ cm） | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |

### 1.4 模型與運算方式（正常光線）

| 裝置 | 模型 | 運算（實際） | FPS p50 | 延遲 p50 | 延遲 p95 | 信心值 | 熱狀態 起→迄 | CPU % | JSON 檔名 |
|---|---|---|---|---|---|---|---|---|---|
| I1 | lite | CPU | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | lite | GPU | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | full | CPU | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | full | GPU | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | heavy | CPU | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | heavy | GPU | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |

### 1.5 兩種比對方式（正常光線、lite、參考姿勢「雙手叉腰」）

| 裝置 | 受測者動作 | 角度分數 p50 | 距離分數 p50 | 偵測率 | JSON 檔名 |
|---|---|---|---|---|---|
| I1 | 照參考姿勢做（雙手叉腰） | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 做別的姿勢（T 字） | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 照做，但手機故意歪約 15 度 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |

判讀：好的比對方法在「照做」時分數高、「做別的」時分數低，兩者差距越大越好；「手機歪斜」時分數不應大幅下降。

### 1.6 連續使用 10 分鐘（熱降頻）

app 開著持續偵測 10 分鐘，在第 0、5、10 分鐘各記錄 30 秒（情境選「正常光線」）。

| 裝置 | 時間點 | FPS p50 | 延遲 p95 | 熱狀態 起→迄 | 電量 | JSON 檔名 |
|---|---|---|---|---|---|---|
| I1 | 0 分 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 5 分 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |
| I1 | 10 分 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 | 待 owner 實機填入 |

### 1.7 agent 已完成的驗證（不是量測數據）

| 項目 | 結果（2026-12-25，本機 macOS 26.6.2、Xcode 26.4） |
|---|---|
| `fvm flutter analyze` | No issues found |
| `fvm flutter test` | 32 個測試全部通過（比對函式、統計、JSON 報告、YUV 轉換、座標旋轉、interface 同步） |
| `fvm flutter build apk --debug`／`--release` | 成功；release APK 的權限只有 `CAMERA`（`aapt2 dump permissions` 確認） |
| `fvm flutter build ios --no-codesign --debug`／`--release` | 成功；`Runner.app` 內含 `MediaPipeTasksVisionC.framework` |
| Android 模擬器（Pixel 7 API 34 arm64，飛航模式）冒煙測試 | 相機（模擬器測試畫面）→ MediaPipe → 結果 → 30 秒記錄 → JSON 寫入，整條流程可執行；JSON 回報 runtime 1.4.0。模擬器與 debug build 的數字不代表實機效能，不列入本報告 |
| iOS 實機 | 未執行（需要簽章與實機） |

---

## 2. 未測

agent 沒有實機，以下全部未測。

### 2.1 五種情境

| 情境 | 需要的條件 | 量測重點 |
|---|---|---|
| 正常光線 | 室內一般照明或白天散射光，距離約 2 m，全身入鏡 | 基準 FPS、延遲、信心值 |
| 低光 | 只留一盞小燈或走廊光（建議用測光 app 記下 lux） | 偵測率與信心值下降幅度 |
| 部分遮擋 | 椅子或桌子遮住膝蓋以下，或一隻手臂被物體擋住 | 被遮關節的信心值是否正確降低、比對分數是否改為「—」而非亂給分 |
| 遠距離 3 m | 腳尖到鏡頭 3 m，正常光線 | 人在畫面中變小時的信心值；模型卡說明 4 m 以上不在設計範圍 |
| 不同身高 | 至少兩位身高差 15 cm 以上的受測者，同一腳架高度 | 偵測率、信心值、比對分數是否受身高影響 |

### 2.2 需要的裝置（建議，由 owner 依手邊裝置調整）

- iOS 至少 2 台：一台近兩年的機種、一台仍可裝 iOS 15 以上的舊機種（套件最低支援 iOS 15）。
- Android 至少 2 台、最好 3 台，涵蓋高階、中階、入門，全部 arm64、Android 9 以上；
  入門機最能看出是否需要「降級模式」。
- 最低可接受組合：iOS 1 台 + Android 1 台（只能回答「能不能跑」，回答不了「支援到哪一級裝置」）。

### 2.3 其他未測項目

- GPU 在各裝置的實際效果與穩定性（官方套件文件說 iPhone 只在 iPhone 15 Pro 測過，Android GPU 僅限 arm64）。
- 長時間（10 分鐘以上）熱降頻與耗電；30 秒的電量變化通常是 0，耗電需要長時間測試或系統工具。
- CPU／GPU 使用率的系統層數據（Xcode Instruments、Android Studio Profiler）；app 內只記錄本程序 CPU 時間。
- 前鏡頭、橫拿手機、多人同框、穿寬鬆衣物、背景雜亂、逆光。
- 正式 app 的相機管線（`mobile/` 的 CameraService）與 spike 不同，整合後要重新量測。
- 畫面沒有人時的誤判率，以及 #114 新增的「是不是人」過濾會不會誤擋真人（門檻見 §4.5）。

---

## 3. 限制

### 3.1 查證來源（查閱日期皆為 2026-12-25）

| 項目 | 來源 | 查到的內容 |
|---|---|---|
| Pose Landmarker 總覽 | https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker （ai.google.dev 的舊網址會 301 轉到這裡） | 支援 Web、Android、iOS／macOS、Python、Flutter；33 個關鍵點；lite／full／heavy 三種模型，輸入 224×224（偵測）＋256×256（landmark），float16；官方頁面**沒有**延遲或準確度數字 |
| Flutter 指南 | https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker/flutter 、 https://developers.google.com/edge/mediapipe/solutions/setup_flutter | 使用 `mediapipe_vision`；Flutter 3.44 以上；Android 9（API 28）以上、iOS 15.0 以上；image／video／liveStream 三種模式 |
| Android 指南 | https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker/android | Gradle 依賴 `com.google.mediapipe:tasks-vision`（文件寫 `latest.release`）；LIVE_STREAM 需非同步 listener；可選 GPU delegate |
| Android SDK 版本 | https://dl.google.com/android/maven2/com/google/mediapipe/group-index.xml | `tasks-vision` 最新 1.5.0 |
| iOS 指南 | https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker/ios | Swift Package Manager：`https://github.com/google-ai-edge/mediapipe` → `MediaPipeTasksVision`；`.liveStream` 用 `detectAsync(image:timestampInMilliseconds:)` |
| iOS CocoaPods | https://trunk.cocoapods.org/api/v1/pods/MediaPipeTasksVision | `MediaPipeTasksVision` 最新 1.0.1（2026-11-11）；官方文件已改以 SPM 說明 |
| MediaPipe 原始碼與授權 | https://github.com/google-ai-edge/mediapipe （最新 release v1.5.0，2026-12-18） | Apache-2.0 |
| `mediapipe_vision` | https://pub.dev/packages/mediapipe_vision 、 https://github.com/google/flutter-mediapipe | 0.7.0（2026-12-17），發布者 `google.dev`，Apache-2.0；首版 0.1.0 為 2026-11-05；0.7.0 釘選 MediaPipe 1.4.0；Android 與 iOS 走 Dart FFI＋build hook 下載官方原生庫，不經 AAR 或 CocoaPods |
| 套件支援矩陣 | https://github.com/google/flutter-mediapipe/blob/main/packages/mediapipe-task-vision/tool/VISION_TASKS_STATUS.md | Pose Landmarker：iOS Metal、Android arm64 GPU；iOS GPU 只在 iPhone 15 Pro（iOS 27）測過，iPad 未測；模擬器只有 CPU |
| 套件平台設定 | https://github.com/google/flutter-mediapipe/blob/main/doc/platform_setup.md | Android minSdk 28；vision 原生庫 arm64 約 13 MB；iOS 需在 `PrivacyInfo.xcprivacy` 宣告 required-reason API |
| 隱私與授權 | https://github.com/google/flutter-mediapipe/blob/main/doc/privacy_and_licenses.md ，以及套件內 `NOTICE` 的「MediaPipe Tasks Privacy Notice」（Last modified: June 5, 2026） | 推論在裝置上、影像不送 Google；**runtime 會上傳使用量 metrics，套件無法關閉**；模型 Apache-2.0；app 須隨附 Google 的 `LICENSE` 與 `NOTICE` |
| 模型卡 | https://huggingface.co/litert-community/MediaPipe-PoseLandmarker-Lite （Full、Heavy 同路徑） | Apache-2.0；檔案大小 lite 5.78 MB、full 9.40 MB、heavy 30.66 MB；摘錄 Google 模型卡 PDF（2021-04-16）的 Pixel 3 數字：lite 約 44 FPS（CPU）／49 FPS（GPU）、full 約 18／40、heavy 約 4／19；不適用：監控與身分辨識、多人同框、距鏡頭 4 m 以上、頭部不在畫面內 |
| 社群套件 | pub.dev API（`/api/packages/<name>`、`/score`） | 見 3.6 |

### 3.2 授權

- MediaPipe 原生庫、`mediapipe_vision`、`mediapipe_core`：Apache-2.0。正式 app 要在「開放原始碼授權」頁隨附 Google 的
  `LICENSE` 與 `NOTICE`（`mediapipe_core` 的 `third_party/`），vision 套件另附 OpenCV carotene notices。
- 三種 Pose 模型：Apache-2.0（模型卡）。
- 模型卡把「任何形式的監控或身分辨識」列為不適用，與 TECHNICAL_DECISIONS 第 7 節「不做臉部辨識或身分比對」一致。
- spike 的相機轉換與座標旋轉改寫自 flutter-mediapipe gallery（Apache-2.0），檔案開頭已註明出處。

### 3.3 隱私：MediaPipe 使用量 metrics

- 依 `NOTICE` 開頭的 MediaPipe Tasks Privacy Notice 與套件的 privacy_and_licenses 文件：
  影像只在裝置上處理；但 runtime 會把**使用量 metrics**（task、執行模式、延遲、輸入數量）上傳到
  `play.googleapis.com/log`，並附 app ID、app 版本與 OS／Dart／Flutter 版本（套件文件記錄較早的 runtime 在 iPhone 上的 User-Agent 還帶有裝置型號）。套件**無法關閉**。
- Android：上傳需要 `INTERNET` 權限。spike release build 沒有這個權限，所以送不出去；
  正式 app 需要連 API，一定會有 `INTERNET`，metrics 就會送出。
- iOS：不需要任何權限就能上傳。spike 在 iOS 上無法從 app 內阻擋，所以 protocol 要求測試全程飛航模式。
- 套件文件建議需要時在網路層「拒絕連線」（不要只丟封包，否則 task 關閉時會等到逾時，iOS 約 4 秒）。
- NOTICE 要求開發者依法取得使用者對這些 metrics 的告知同意；App Store 的 App Privacy 也要申報。
  這是 DATA_PRIVACY_SECURITY「Consent events」與「Vendor due diligence」範圍內的事，需要 owner 決定。
- 原生 SDK（Android AAR、iOS SPM）適用同一份 Privacy Notice，改走 platform channel 不會避開這件事。

### 3.4 平台支援

| 項目 | 內容 | 對 PoseGo 的影響 |
|---|---|---|
| Android 最低版本 | API 28（Android 9） | `mobile/` 目前 minSdk 24，導入時要改成 28，會排除 Android 7–8 裝置 |
| Android ABI | arm64-v8a、x86_64；32 位元 armeabi-v7a 可用 CPU | GPU 只在 arm64 實機 |
| iOS 最低版本 | 15.0 | 與 `mobile/` 一致 |
| iOS 整合 | build hook 內嵌 `MediaPipeTasksVisionC.framework`，不需 CocoaPods | 與 `mobile/` 採用的 SPM 不衝突（實測 spike iOS 建置成功） |
| App Store | 需在 `ios/Runner/PrivacyInfo.xcprivacy` 宣告 FileTimestamp、UserDefaults 的 required-reason | 正式導入時加上；spike 不上架，未加 |
| App 大小 | spike release APK 151.7 MB（三種 ABI、三個模型都打包）；iOS release `Runner.app` 86.8 MB（含三個模型約 45.8 MB） | 正式版只帶一個模型、用 App Bundle，可大幅縮小；實際增量待正式整合時量 |
| 建置網路 | 第一次建置要從 `storage.googleapis.com` 下載原生庫 | CI 需要能連外，或用 `asset_source` 指向內部鏡像 |

### 3.5 套件成熟度

- 0.x 版、首發不到兩個月、六週內 12 個版本，0.7.0 仍有 breaking change（瀏覽器端），API 仍可能變動。
- 套件釘選 MediaPipe 1.4.0，而原生 SDK 已到 1.5.0；新功能與修正會晚一步到 Flutter。
- 正式導入時要鎖定確切版本（`pubspec.lock` 已鎖），升級需重新跑實機量測。

### 3.6 其他 Flutter 套件（2026-12-25，pub.dev）

| 套件 | 最新版本／日期 | 發布者 | 授權 | 30 天下載 | 說明 |
|---|---|---|---|---|---|
| `mediapipe_vision` | 0.7.0／2026-12-17 | google.dev | Apache-2.0 | 7,576 | **官方**，MediaPipe Tasks 1.4.0，Android／iOS／桌面／Web |
| `google_mlkit_pose_detection` | 1.0.3／2026-11-13 | flutter-ml.dev（社群） | MIT（plugin） | 44,699 | 包 Google ML Kit Pose Detection，不是 MediaPipe Tasks；ML Kit 另有服務條款 |
| `pose_detection` | 4.0.3／2026-12-23 | hugo.ml | Apache-2.0 | 2,488 | 自己用 LiteRT 跑模型，跨六個平台 |
| `flutter_pose_detection` | 0.4.1／2026-01-01 | 未驗證 | MIT | 357 | 包 MediaPipe PoseLandmarker |
| `flutter_mp_pose_landmarker` | 0.1.9／2026-08-12 | 未驗證 | 未標示 | 272 | MediaPipe＋CameraX，僅 Android／iOS |
| `flutter_mediapipe_vision` | 0.3.2／2026-08-01 | ainkin.com | MIT-0 | 176 | 只包 pose landmark |
| `kwon_mediapipe_landmarker` | 0.0.3／2026-02-02 | 未驗證 | Apache-2.0 | 165 | Face＋Pose |
| `thinksys_mediapipe_plugin` | 0.0.13／2024-10-22 | thinksys.com | 未標示 | 308 | 只支援 iOS，兩年未更新 |

### 3.7 spike 的架構限制

- Android 的 YUV→RGBA 轉換在 Dart 主 isolate 執行，會佔用 UI 執行緒；耗時單獨記錄在 `conversionMs`。正式版應評估改到原生或背景 isolate。
- 疊圖假設相機預覽與 image stream 的長寬比相同；某些 Android 裝置兩者不同時骨架會略為偏移（不影響數據）。
- 前鏡頭在 Android 預覽是鏡像，座標跟著鏡像；距離比對對鏡像敏感，所以量測一律用後鏡頭。
- 只取第一個人（`numPoses: 1`），只用 2D 座標，z 未使用。
- 信心值用 MediaPipe 的 `visibility`，沒有就用 `presence`。
- 參考姿勢是手寫的固定座標，比對分數的容許值（角度 60 度、距離 0.5 倍軀幹長）是暫定值，不代表正式評分。
- debug build 是 JIT，數據不可用；app 在 debug build 會顯示紅色警告。

---

## 4. 建議

> 以下是依查證結果與單元測試提出的建議。凡是涉及效能數字的部分都是**待驗證假設**，要等「實測」一節填完再確認或修正。

### 4.1 整合方式：採用官方 `mediapipe_vision`

理由：

1. Google 官方維護、官方文件直接引用，Android 與 iOS 都用 Google 的 MediaPipe 原生庫，與原生 SDK 同源。
2. 一套 Dart API 涵蓋兩個平台，不必維護 Kotlin 與 Swift 兩份 platform channel。
3. 有 live stream 模式的丟幀機制與 `VisionImage.deferred`（被丟的畫面不做格式轉換），適合即時教練。
4. Apache-2.0，模型版本與 SHA-256 由套件釘選，建置可重現。
5. 透過 `PoseEstimator` interface 隔離，日後若要換成原生 SDK 或其他方案，只改 adapter。

考慮過、目前不採用：

| 做法 | 不採用的原因 |
|---|---|
| platform channel 接原生 MediaPipe Tasks SDK（Android `tasks-vision` 1.5.0、iOS SPM） | 要維護兩份原生程式與相機管線；隱私上的 metrics 問題一樣存在。若 `mediapipe_vision` 在實測中有無法接受的問題（例如效能或穩定性），這是備案 |
| `google_mlkit_pose_detection` | 不是 MediaPipe Tasks，模型與參數不同，偏離 TECHNICAL_DECISIONS 的選型；plugin 為社群維護，ML Kit 另有條款 |
| 其他社群套件 | 維護者未驗證、下載量低或久未更新，沒有官方套件的理由 |

### 4.2 比對方式（待實測驗證）

單元測試（`spike/pose_landmarker/test/pose_matching_test.dart`）已確認的行為：

| 情況 | 角度比對 | 距離比對 |
|---|---|---|
| 平移、等比縮放（站遠或偏一邊） | 不影響 | 不影響 |
| 手機歪 20 度 | 不影響 | 扣分明顯 |
| 腿長 1.3 倍 | 幾乎不影響（> 99 分） | 扣分明顯 |
| 手的位置不同但關節角度相同 | 分不出來 | 分得出來 |
| 低信心關鍵點 | 該關節不計 | 該點不計；缺肩或髖時無法計算 |

初步建議：**以正規化關節角度為主**（腳架拍攝時手機可能沒放正、使用者身材各異），
再加少量相對位置規則補足角度比對看不到的部分（例如「手在頭上方」「雙腳與肩同寬」）。
要等 1.5 節的實測確認：照做與不照做的分數差距、手機歪斜時的穩定性。

### 4.3 支援裝置矩陣門檻（待驗證假設）

| 等級 | 條件（正常光線、lite、後鏡頭，release build） | 產品行為 |
|---|---|---|
| A：完整即時教練 | FPS p50 ≥ 15 且 30 秒內每秒最低 ≥ 10；延遲 p95 ≤ 500 ms；偵測率 ≥ 90%；12 關節信心值平均 ≥ 0.7；連續 10 分鐘熱狀態不進入 iOS serious／Android severe | 即時修正提示、穩定後自動快門 |
| B：降級模式 | FPS p50 8–15 或延遲 p95 500–1000 ms | 放慢提示頻率、關閉自動快門或延長穩定判定時間 |
| C：不支援即時 AI | 低於 B，或 Android 9 以下 | 只保留手動拍照與姿勢圖鑑；AI 失效時拍照不得中斷（PoseEstimator 註解的既有要求） |

門檻數字（15 FPS、500 ms、90%、0.7）是依一般即時互動經驗訂的起點，**沒有實測依據**；
實測後依資料調整，並記錄調整理由。

### 4.5 「是不是人」的過濾（#114，待實機驗證）

實機（iPhone 17 Pro）對著桌上紙張、畫面沒有人時，Pose Landmarker 仍在右上角回傳一副骨架；原本只要模型回傳
一組點，即時教練就當成有人。現在 `MediaPipePoseEstimator` 在發出 `PoseFrame` 前先經 `PersonPresenceFilter`
（`mobile/lib/core/pose/person_presence_filter.dart`）判斷，不通過就發出空的 `landmarks`：骨架清掉、
不出修正提示、不觸發自動倒數；處理速度量測不受影響（空畫面照常發出）。

門檻全部集中在 `mobile/lib/core/pose/pose_detection_thresholds.dart`，數字是起點，**沒有實測依據**：

| 常數 | 值 | 條件 | 理由 |
|---|---|---|---|
| `kPersonCoreMinConfidence` | 0.6 | 雙肩、雙髖四點的信心值（visibility，沒有時用 presence）都要達到 | 比單點繪製門檻與模型 presence 門檻（都是 0.5）高一級，勉強過模型門檻的誤判骨架過不了 |
| `kPersonBoxLandmarkMinConfidence` | 0.5 | 計算外框時只算信心值達到的點 | 與畫面上會畫出來的點一致 |
| `kPersonMinBoxExtent` | 0.25 | 骨架外框的長邊（以畫面寬高為 1）至少佔畫面 1/4 | 腳架拍攝時人通常佔畫面高度一半以上；太小時角度也不準，實機誤判是角落的小骨架 |
| `kPersonRequiredConsecutiveFrames` | 3 | 連續 3 個畫面都通過才顯示；任一畫面不通過立刻清掉並重新累積 | 15–30 FPS 下約 0.1–0.2 秒延遲，擋掉單一畫面閃一下 |

MediaPipe 原生選項：`mediapipe_vision` 0.7.0 的 `PoseLandmarkerOptions` 支援 `minPoseDetectionConfidence`、
`minPosePresenceConfidence`、`minTrackingConfidence`，並經 FFI 傳到原生 C API（查 pub cache 原始碼
`lib/src/io/native_pose_landmarker.dart`）；官方文件三者預設都是 0.5（Pose Landmarker 頁面 Configuration
options，查閱日期 2026-12-28）。本次**維持 0.5**，只改成明確傳入具名常數（`kPoseMinDetectionConfidence` 等）：
模型端門檻會一併影響真人在低光、遠距離的追蹤，沒有實測前先只加可單元測試的 Dart 端過濾。

待 owner 實機確認：

1. 對著紙張、牆面、雜亂桌面等沒有人的畫面，骨架是否不再出現。
2. 真人正面全身、半身、坐姿、站遠（約 3 m）時，骨架是否照常出現、出現前的延遲是否察覺得到。
3. 側身姿勢：遠側的肩或髖被擋住時信心值可能低於 0.6，會被當成沒有人；若常發生，考慮降低
   `kPersonCoreMinConfidence` 或改成「每側至少一點」。
4. 只拍上半身（髖不在畫面內）時會被當成沒有人；這是 #114 要求「雙肩、雙髖都要達標」的結果，若要支援半身構圖需另開 issue。
5. 若 Dart 端過濾後仍有誤判，再調高 `kPoseMinDetectionConfidence`／`kPoseMinPresenceConfidence`（例如 0.6）並比較真人偵測率。

### 4.4 需要 owner 決定的事

1. **MediaPipe 使用量 metrics**：接受並在隱私權政策與 App Privacy 申報、取得同意；或在網路層封鎖該端點（需評估可行性與維護成本）；或改找不會回傳 metrics 的方案。
2. **Android minSdk 由 24 調到 28**：是否接受放棄 Android 7–8 裝置。
3. **測試裝置**：用哪幾台跑實測（至少 iOS 1 台＋Android 1 台；建議 iOS 2 台＋Android 3 台）。
4. **模型選擇**：lite 以外的 full／heavy 是否要列入正式版考量（影響 app 大小與裝置門檻）。
5. **0.x 套件風險**：是否接受依賴首發不到兩個月的官方套件，或要求保留原生 SDK 備案的預算。
