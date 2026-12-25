# posego_pose_spike — MediaPipe Pose Landmarker 可行性 spike

issue #10 的獨立 Flutter 專案，不隨正式 app 發佈，也不被 `mobile/` 引用。
結果與結論見 [docs/AI_SPIKE_REPORT.md](../../docs/AI_SPIKE_REPORT.md)，實機測試步驟見
[docs/AI_SPIKE_PROTOCOL.md](../../docs/AI_SPIKE_PROTOCOL.md)。

## 做了什麼

- 以 Google 官方 Flutter 套件 [`mediapipe_vision`](https://pub.dev/packages/mediapipe_vision) 0.7.0
  （MediaPipe runtime 1.4.0）實作 `mobile/` 的 `PoseEstimator` interface：
  `lib/pose/mediapipe_pose_estimator.dart`。
- 畫面：相機預覽、骨架疊圖、即時 FPS／延遲／信心值、兩種比對分數、情境選單、
  「記錄 30 秒」寫出 JSON 並可分享。
- 兩種比對方法：`lib/matching/pose_matching.dart` 的 `jointAngleScore`（正規化關節角度）
  與 `landmarkDistanceScore`（landmark 距離），單元測試在 `test/pose_matching_test.dart`。
- 不儲存、不上傳影像；release build 沒有 INTERNET 權限（見下方「隱私」）。

## PoseEstimator interface 的引用方式

`lib/core/pose/pose_estimator.dart` 是 `mobile/lib/core/pose/pose_estimator.dart` 的**逐字複本**。
不用 path 依賴，是因為依賴 `posego` 套件會把 go_router、permission_handler 等 app 外掛一起帶進 spike。
`test/pose_estimator_sync_test.dart` 會比對兩個檔案，mobile 改了 interface 而 spike 沒跟上時測試失敗；
同步方式：`cp ../../mobile/lib/core/pose/pose_estimator.dart lib/core/pose/`。

## 準備與建置

Flutter 版本由 `.fvmrc` 固定（與 `mobile/` 相同，3.47.6）。

```sh
cd spike/pose_landmarker
fvm install
tool/download_models.sh            # 必要：lite（官方釘選，bundle_models）
tool/download_models.sh full heavy # 選用：full、heavy
fvm flutter analyze
fvm flutter test
fvm flutter build apk --release                 # Android
fvm flutter build ios --no-codesign --release   # iOS（實機安裝需簽章，見 protocol）
```

- 模擬器只能確認流程能跑，**數據不可用**；量測一律用實機的 release build。
- 第一次建置時，`mediapipe_vision` 的 build hook 會從 `storage.googleapis.com` 下載 MediaPipe 原生庫
  並驗證 SHA-256；這是建置機的網路，app 執行時不會下載任何東西。
- 畫面底部的「MediaPipe 自我檢查（不用相機）」可確認原生庫與模型能載入（相機有問題時用來排除）。

## 模型檔

| 變體 | 來源 | 位置 | 進版控 |
|---|---|---|---|
| lite | `dart run mediapipe_core:bundle_models`（`mediapipe_vision` 釘選版本與 SHA-256） | `assets/mediapipe/`（檔名是 SHA-256，沒有 `.task` 副檔名） | 否 |
| full | `tool/download_models.sh full`（HuggingFace litert-community 固定 revision，驗證 SHA-256） | `assets/models/pose_landmarker_full.task` | 否 |
| heavy | `tool/download_models.sh heavy`（同上） | `assets/models/pose_landmarker_heavy.task` | 否 |

## 隱私

- 相機畫面只在記憶體中轉換後交給裝置上的 MediaPipe，不存檔、不上傳。JSON 只有統計值，沒有影像或原始 landmark。
- Android release build 的權限只有 `CAMERA`（manifest 以 `tools:node="remove"` 移除外掛合併進來的網路與儲存權限）。
  debug／profile build 另有 Flutter 開發工具需要的 `INTERNET`。
- **MediaPipe runtime 本身會把使用量 metrics（不含影像）傳給 Google，套件無法關閉**。
  Android 沒有 INTERNET 權限時送不出去；iOS 不需要權限，所以實機測試時兩個平台都開飛航模式。
  詳見報告「限制」一節。

## 程式結構

```text
lib/
├── main.dart
├── core/pose/pose_estimator.dart        # mobile interface 的逐字複本
├── pose/
│   ├── mediapipe_pose_estimator.dart     # PoseEstimator 實作、自我檢查
│   ├── camera_frames.dart                # CameraImage → VisionImage、旋轉與鏡像
│   └── blazepose_topology.dart           # 33 個關鍵點編號與骨架連線
├── matching/
│   ├── pose_matching.dart                # jointAngleScore、landmarkDistanceScore
│   └── reference_poses.dart              # 手寫的固定參考姿勢
├── metrics/
│   ├── stats.dart                        # 百分位數、每秒 FPS、分佈
│   ├── session_report.dart               # 情境、30 秒記錄、JSON 報告
│   └── report_store.dart                 # 存檔與分享
├── device/device_metrics.dart            # 型號、熱狀態、電量、程序 CPU 時間（MethodChannel）
└── ui/                                   # 畫面與骨架疊圖
```
