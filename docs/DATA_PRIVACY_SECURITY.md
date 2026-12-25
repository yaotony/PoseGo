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
                                                                          └─> 拍完立刻搬進 App 私有目錄（LocalPhotoStore）
                                                                                └─> 使用者按「存進相簿」才新增到系統相簿（gal）
```

1. **權限**：進入腳架拍攝畫面時只「查詢」權限（不跳系統對話框）。未詢問或拒絕時先顯示 App 內說明頁，使用者按下「允許相機」才呼叫系統請求；永久拒絕或受限制時只提供「前往設定」。`PluginCameraService.initialize` 在權限未允許時直接拒絕開相機。
2. **預覽影格**：只在記憶體裡交給原生預覽 texture 顯示，不寫檔、不經過 Dart 端的影像串流、不送出裝置。目前沒有開啟 `startImageStream`；之後接裝置端姿勢辨識（`PoseEstimator`）時，影格同樣只在裝置上處理。
3. **不錄音**：`CameraController` 以 `enableAudio: false` 建立。Android manifest 移除 camera 套件合併進來的 `RECORD_AUDIO` 與 `WRITE_EXTERNAL_STORAGE`，只保留 `CAMERA`。
4. **照片**：按下快門（或倒數到 0）後，camera 套件先把 JPEG 寫到 App 暫存目錄（Android 為 App cache、iOS 為 `NSTemporaryDirectory()`），`LocalPhotoStore.adopt` 立刻把它搬進 **App 私有目錄** `<getApplicationSupportDirectory()>/photos/`：Android 為 App 內部儲存（`/data/data/<package>/files/photos`）、iOS 為沙盒的 `Library/Application Support/photos`。這個目錄其他 App 與 iOS「檔案」App 都讀不到，系統也不會因空間不足而清除；檔名只含照片 id，不含位置或使用者資訊。
   - **不自動上傳**：照片的所有出口只有兩個，都由使用者在「檢視連拍」頁按下才發生——存進系統相簿（見下），或刪除。程式沒有任何網路呼叫；上傳只會在使用者主動選擇雲端功能時發生（見上方 Default behavior 第 3 點）。
   - **存進系統相簿**（`GalGalleryAccess`，pub.dev `gal` 套件）：只要求「新增照片」權限，不讀取相簿。按下「存進相簿」後，若尚未取得權限，先顯示 App 內說明（只新增這張、不讀取其他照片、不上傳），使用者按「繼續」才呼叫系統請求；被拒絕時說明「照片仍保留在姿拍裡」並提供「前往設定」，照片不會遺失。iOS 為 `NSPhotoLibraryAddUsageDescription`；Android 10（API 29）以上寫入 MediaStore，不需要任何儲存權限，只有 Android 9（API 28）以下才宣告 `WRITE_EXTERNAL_STORAGE`（`android:maxSdkVersion="28"`）。仍不宣告 `READ_EXTERNAL_STORAGE`、`READ_MEDIA_IMAGES` 與 iOS 的完整相簿讀取權限。
   - **刪除與清除**：檢視頁刪除單張前一定先確認（已存進系統相簿的副本不會被刪）；「我的」頁的「清除本機照片」會在確認後刪除私有目錄裡所有照片並顯示張數。
   - **系統備份**：私有照片目錄已排除系統備份（#61），照片不會進入 iCloud／iTunes 裝置備份、Android 雲端備份或裝置對裝置遷移。Android 12 以上由 `data_extraction_rules.xml`（`cloud-backup` 與 `device-transfer` 都排除 `photos`）、Android 11 以下由 `backup_rules.xml`（`android:fullBackupContent`）處理，規則的 domain 為 `file`（`filesDir` 即 `getApplicationSupportDirectory()`）；iOS 在照片目錄建立或首次使用時，由 `BackupExclusion` adapter 經 MethodChannel 對目錄設定 `NSURLIsExcludedFromBackupKey`。設定失敗時不阻擋拍照，下次使用重試。使用者按「存進相簿」寫入系統相簿的副本不在私有目錄，依使用者自己的系統相簿設定備份（例如 iCloud 照片），不受此排除影響；換新手機時，App 私有照片不會還原，需先存進系統相簿。見 THREAT_MODEL PHO-01。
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
