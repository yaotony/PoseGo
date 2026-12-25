# PoseGo — Privacy and Security Requirements

## Data classification
- Account identifiers and preferences: personal data.
- Pose landmarks: potentially personal when linked to a user/session.
- Original photos/video: highly sensitive user content.
- Billing receipts and subscription state: financial/account metadata.
- Operational logs: must not contain photos, access tokens, or unnecessary personal data.

## Default behavior
1. Process live camera frames on-device.
2. Do not upload continuous video.
3. Do not upload photos unless the user explicitly chooses a cloud feature.
4. Do not use user media for model training by default.
5. Offer deletion of uploaded media and account data, subject to legal retention obligations.
6. Use short-lived signed URLs and private buckets.
7. Avoid logging raw landmarks if they are not needed for diagnostics.

## 相機資料流（只在裝置上）

實作：`mobile/lib/core/camera/plugin_camera_service.dart`（`PluginCameraService`，以 pub.dev 官方 `camera` 套件實作 `CameraService`）。

```
相機感光元件 ──> camera 套件（原生 CameraX／AVFoundation）──> 預覽 texture ──> 拍攝畫面
                                                      └─> takePicture ──> App 暫存目錄的 JPEG
```

1. **權限**：進入腳架拍攝畫面時只「查詢」權限（不跳系統對話框）。未詢問或拒絕時先顯示 App 內說明頁，使用者按下「允許相機」才呼叫系統請求；永久拒絕或受限制時只提供「前往設定」。`PluginCameraService.initialize` 在權限未允許時直接拒絕開相機。
2. **預覽影格**：只在記憶體裡交給原生預覽 texture 顯示，不寫檔、不經過 Dart 端的影像串流、不送出裝置。目前沒有開啟 `startImageStream`；之後接裝置端姿勢辨識（`PoseEstimator`）時，影格同樣只在裝置上處理。
3. **不錄音**：`CameraController` 以 `enableAudio: false` 建立。Android manifest 移除 camera 套件合併進來的 `RECORD_AUDIO` 與 `WRITE_EXTERNAL_STORAGE`，只保留 `CAMERA`。
4. **照片**：按下快門後由 camera 套件寫到 App 自己的暫存目錄（Android 為 App cache、iOS 為 `NSTemporaryDirectory()`），其他 App 讀不到，系統可能在空間不足時清除。這個版本還沒有存進系統相簿，也沒有任何上傳；上傳只會在使用者主動選擇雲端功能時發生（見上方 Default behavior 第 3 點）。iOS `Info.plist` 已備好 `NSPhotoLibraryAddUsageDescription`（只新增、不讀取），供之後「存到照片」使用。
5. **生命週期**：App 進背景（`inactive`／`hidden`／`paused`）或離開拍攝畫面時釋放相機，回前景再重新查詢權限並開啟；開關相機依呼叫順序排隊，不會在背景留下開著的相機。系統的相機使用指示燈是最後一道防線。
6. **網路**：相機相關程式碼沒有任何網路呼叫；release 版 Android 合併後的 manifest 仍沒有 `INTERNET` 權限（camera 套件依賴的 androidx.media3 會帶入 `ACCESS_NETWORK_STATE`，只能查詢網路狀態，不能連網）。

## Required controls
- TLS in transit; encryption at rest.
- Secrets stored in deployment secret manager, never committed.
- RBAC for admin console; MFA for privileged roles.
- Rate limits and abuse protection.
- Audit trail for admin content changes and sensitive access.
- Retention policy and deletion workflow.
- Vendor due diligence for AI providers, including retention, training use, region and subprocessors.
- Privacy notice and consent text reviewed for Taiwan PDPA and target-market laws.

## Consent events
Record the purpose, policy version, timestamp, user, and withdrawal where applicable. Consent must be granular for:
- optional cloud photo critique,
- optional cloud scene analysis,
- optional product-improvement data contribution (off by default).

## Incident response
Define breach triage, containment, notification decision process, credential rotation and evidence preservation before public launch.
