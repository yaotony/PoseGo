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
                                                      ├─> takePicture ──> App 暫存目錄的 JPEG
                                                      │                   └─> 拍完立刻搬進 App 私有目錄（LocalPhotoStore）
                                                      │                         └─> 使用者按「存進相簿」才新增到系統相簿（gal）
                                                      └─> image stream（記憶體）──> 裝置上的 MediaPipe ──> 骨架關鍵點 ──> 拍攝畫面疊圖
```

1. **權限**：進入腳架拍攝畫面時只「查詢」權限（不跳系統對話框）。未詢問或拒絕時先顯示 App 內說明頁，使用者按下「允許相機」才呼叫系統請求；永久拒絕或受限制時只提供「前往設定」。`PluginCameraService.initialize` 在權限未允許時直接拒絕開相機。
2. **預覽影格**：只在記憶體裡交給原生預覽 texture 顯示，不寫檔、不送出裝置。即時姿勢教練開啟時（issue #31），`PluginCameraService` 以 `startImageStream` 把影格交給 `MediaPipePoseEstimator`：Android 在 Dart 記憶體中降取樣並轉成 RGBA、iOS 直接複製 BGRA，交給裝置上的 MediaPipe 後即丟棄，不寫檔、不上傳。輸出只有 33 個關鍵點座標與可信度，只用來畫骨架，不記錄、不上傳。
3. **不錄音**：`CameraController` 以 `enableAudio: false` 建立。Android manifest 移除 camera 套件合併進來的 `RECORD_AUDIO` 與 `WRITE_EXTERNAL_STORAGE`，只保留 `CAMERA`。
4. **照片**：按下快門（或倒數到 0）後，camera 套件先把 JPEG 寫到 App 暫存目錄（Android 為 App cache、iOS 為 `NSTemporaryDirectory()`），`LocalPhotoStore.adopt` 立刻把它搬進 **App 私有目錄** `<getApplicationSupportDirectory()>/photos/`：Android 為 App 內部儲存（`/data/data/<package>/files/photos`）、iOS 為沙盒的 `Library/Application Support/photos`。這個目錄其他 App 與 iOS「檔案」App 都讀不到，系統也不會因空間不足而清除；檔名只含照片 id，不含位置或使用者資訊。
   - **不自動上傳**：照片的所有出口只有兩個，都由使用者在「檢視連拍」頁按下才發生——存進系統相簿（見下），或刪除。程式沒有任何網路呼叫；上傳只會在使用者主動選擇雲端功能時發生（見上方 Default behavior 第 3 點）。
   - **存進系統相簿**（`GalGalleryAccess`，pub.dev `gal` 套件）：只要求「新增照片」權限，不讀取相簿。按下「存進相簿」後，若尚未取得權限，先顯示 App 內說明（只新增這張、不讀取其他照片、不上傳），使用者按「繼續」才呼叫系統請求；被拒絕時說明「照片仍保留在姿拍裡」並提供「前往設定」，照片不會遺失。iOS 為 `NSPhotoLibraryAddUsageDescription`；Android 10（API 29）以上寫入 MediaStore，不需要任何儲存權限，只有 Android 9（API 28）以下才宣告 `WRITE_EXTERNAL_STORAGE`（`android:maxSdkVersion="28"`）。仍不宣告 `READ_EXTERNAL_STORAGE`、`READ_MEDIA_IMAGES` 與 iOS 的完整相簿讀取權限。
   - **刪除與清除**：檢視頁刪除單張前一定先確認（已存進系統相簿的副本不會被刪）；「我的」頁的「清除本機照片」會在確認後刪除私有目錄裡所有照片並顯示張數。
   - **系統備份**：私有照片目錄已排除系統備份（#61），照片不會進入 iCloud／iTunes 裝置備份、Android 雲端備份或裝置對裝置遷移。Android 12 以上由 `data_extraction_rules.xml`（`cloud-backup` 與 `device-transfer` 都排除 `photos`）、Android 11 以下由 `backup_rules.xml`（`android:fullBackupContent`）處理，規則的 domain 為 `file`（`filesDir` 即 `getApplicationSupportDirectory()`）；iOS 在照片目錄建立或首次使用時，由 `BackupExclusion` adapter 經 MethodChannel 對目錄設定 `NSURLIsExcludedFromBackupKey`。設定失敗時不阻擋拍照，下次使用重試。使用者按「存進相簿」寫入系統相簿的副本不在私有目錄，依使用者自己的系統相簿設定備份（例如 iCloud 照片），不受此排除影響；換新手機時，App 私有照片不會還原，需先存進系統相簿。見 THREAT_MODEL PHO-01。
5. **生命週期**：App 進背景（`inactive`／`hidden`／`paused`）或離開拍攝畫面時釋放相機，回前景再重新查詢權限並開啟；開關相機依呼叫順序排隊，不會在背景留下開著的相機。系統的相機使用指示燈是最後一道防線。
6. **網路**：相機相關程式碼沒有任何網路呼叫。#31 的 release APK 沒有 `INTERNET` 權限（2026-12-25 以 `aapt2 dump permissions` 確認）；#39 為了登入後同步收藏與拍攝 session metadata 在 main manifest 加入 `INTERNET`，合併 #39 之後 release 版有網路能力，但相機畫面、照片與關鍵點仍不經任何網路呼叫。MediaPipe 的使用量 metrics 見下一節。

## MediaPipe 使用量 metrics（issue #31）

即時姿勢教練使用 Google 官方 `mediapipe_vision` 0.7.0（MediaPipe 原生庫 1.4.0）。依套件隨附 `NOTICE` 開頭的
「MediaPipe Tasks Privacy Notice」（Last modified: June 5, 2026）與套件文件
[privacy_and_licenses.md](https://github.com/google/flutter-mediapipe/blob/main/doc/privacy_and_licenses.md)（查閱日期 2026-12-25）：

| 項目 | 內容 |
|---|---|
| 會送出什麼 | 使用量與效能 metrics：task 種類、執行模式、處理延遲、輸入數量；附 App ID 與版本、OS／Dart／Flutter 版本（舊版 runtime 在 iPhone 上的 User-Agent 另含裝置型號）。**不含影像或關鍵點** |
| 送到哪裡 | Google（`https://play.googleapis.com/log`），用途依 Google 隱私權政策 |
| 什麼時候 | 套件文件觀察到的行為是每次 MediaPipe task 關閉時送一次 |
| 能否由套件關閉 | 不能。`NOTICE` 要求開發者依法取得使用者的告知同意；App Store 的 App Privacy 也要申報 |
| Android 目前狀態 | #39 起 main manifest 有 `INTERNET`，metrics 會送出（#31 單獨時 release 版沒有 `INTERNET`，送不出去） |
| iOS 目前狀態 | 不需要任何權限即可送出 |

**告知**：App「我的 → AI 與授權說明」說明上述 metrics 與關閉方式，並可開啟完整授權頁（含 `NOTICE` 全文）。

**關閉方式**：

1. **App 內**：「我的 → 隱私與同意 → 即時姿勢教練」（即「裝置端姿勢辨識」同意）撤回後，拍攝畫面不再建立 MediaPipe task、
   不再送任何畫面給 MediaPipe，因此不會再產生新的 metrics；拍照、計時器、快門照常可用。若本次執行期間已建立過 task，
   撤回後該 task 立即停止處理畫面。撤回狀態存在本機，App 重開後仍然有效（見下一節「同意與撤回」）。
2. **網路層**（企業或測試環境）：在網路層拒絕連到 `play.googleapis.com/log`；推論不受影響。要「拒絕連線」而不是丟封包，
   否則 task 關閉時會等到逾時（iOS 約 4 秒）。

**首次使用前同意（已實作，issue #60）**：預設改為「首次使用前先取得同意」，不再預設開啟。第一次進拍攝畫面時，
相機權限通過後、拍攝畫面前會先出現「裝置端姿勢辨識」同意畫面，說明關鍵點只在手機上計算且不上傳、MediaPipe 使用量
metrics 的內容與在「我的」關閉的方式，並連到隱私政策。未同意前不啟動 `PoseEstimator`、不載入 MediaPipe，骨架與提示不出現，
手動快門照常可用。規則見下一節。

**仍待 owner 決定**：隱私權政策與 App Privacy 申報內容。iOS 上架前另需在 `ios/Runner/PrivacyInfo.xcprivacy` 宣告 MediaPipe 使用的
required-reason API（FileTimestamp `C617.1`、UserDefaults `CA92.1`，見套件文件），本 issue 尚未加入。
## 同意紀錄同步（issue #40）

設定了 API 位址（`POSEGO_API_BASE_URL`）且已登入時，`SyncedConsentStore` 把**雲端用途**的決定寫到伺服器；
裝置端姿勢辨識（`on_device_live_coach`）只存本機，不送伺服器。未登入時完全只有本機行為。

- **本機為準、先生效**：開關一按就生效，網路結果不影響目前狀態。送不出去（網路、逾時、5xx、401、429）時，
  用途代碼記在 shared_preferences（`posego.consent.pendingSync`），App 啟動、登入或下一次變更時補送；
  送的永遠是該用途目前的本機決定。被伺服器明確拒絕（其他 4xx）的不再重送。登出時清空待送。
- **送出的內容**：用途代碼、同意或拒絕、政策版本、畫面顯示語系、畫面上該項目標題與說明文字的 SHA-256、
  `source`（ios／android）、App 版本（例如 `0.1.0+1`）。**不送時間**，伺服器以收到的時間為準。
  撤回只送用途代碼（`POST /consents/{purpose}/withdraw`）。
- **伺服器端（`/api/v1/consents`）**：一筆紀錄代表一次決定，只新增；撤回是對有效同意設定一次 `withdrawn_at`。
  另記 `request_id`（對照 access log）與 `subject_ref`（見下方「帳號刪除」）。資料庫 trigger 擋下 DELETE
  與其他欄位的 UPDATE（THREAT_MODEL §6、CON-04）。
- **限制**：伺服器目前只檢查用途代碼與格式，沒有「各用途最低政策版本」的設定；也沒有伺服器端同意檢查點
  （雲端功能尚未實作，CON-01）。條款全文尚未定稿，雜湊對象暫時是 App 畫面上該項目的標題與說明。

## 帳號刪除（issue #40）

「我的 → 帳號 → 刪除帳號」，兩步確認（說明會刪除什麼 → 無法復原）後執行：

1. **已登入**：呼叫 `DELETE /api/v1/me`。伺服器在同一個交易內：
   - 撤回所有有效同意；
   - 刪除該使用者的拍攝 session（連帶 `session_participants`、`photo_records`、`photo_evaluations`）與 `recommendations`，
     不留下無主資料（THREAT_MODEL DB-06）；
   - 刪除 `users` 列：`favorites`、`user_preferences`、`subscriptions` 隨外鍵一併刪除；
   - `consent_records` 的 `user_id` 設為 NULL，只留以 `subject_ref`（`HMAC-SHA256(CONSENT_SUBJECT_KEY, OIDC sub)`）
     對應的假名化紀錄，作為同意與撤回的舉證：紀錄本身看不出是誰，只有拿同一個 OIDC sub 與伺服器金鑰重算才對得上；
   - `ai_usage_logs` 的 `user_id` 設為 NULL（目前沒有寫入；保存方式待法務決定）。
   API 成功後才清本機資料（收藏、最近看過、同意紀錄、待送）並登出；API 失敗時什麼都不刪，可以再試一次。
   刪除後若同一個 OIDC token 還有效又呼叫 API，會是一個全新的空帳號。
2. **未登入**（或沒有設定 API 位址）：伺服器上沒有這個人的資料，只清本機資料。
3. 無障礙設定與「已看過拍攝教學」是這支手機的設定，不清除。
4. 照片物件儲存尚未建置，沒有 bucket 物件要刪；建置時刪除流程要先刪物件（THREAT_MODEL OBJ-04）。
5. 同意與帳號刪除端點都標 `@sensitive`：Redis 不可用時速率限制 fail-closed，回 503（#35）。

**待 owner 決定**（THREAT_MODEL §9 Q2）：刪帳號後同意紀錄的保存方式。目前實作 §6.2 的建議（保留假名化紀錄）；
假名化紀錄要保存多久（法務建議的舉證期間）尚未決定，目前沒有清除這些紀錄的排程。

## 資料保存期限（issue #40）

| 資料 | 保存期限 | 清除方式 |
|---|---|---|
| 拍攝 session（`sessions`，含其 `photo_records` 等） | `DATA_RETENTION_DAYS` 天，以 `started_at` 計算；**預設 365 天為暫定值，待 owner 決定** | 排程每天執行 `python -m app.retention`（`--dry-run` 只計數）；帳號已刪除的無主 session 一樣清除 |
| 收藏（`favorites`） | 到使用者移除或刪除帳號 | 使用者操作、刪除帳號 |
| 同意紀錄（`consent_records`） | 帳號存在期間保留；刪除帳號後以假名化形式保留，期間待法務決定 | 尚未實作 |
| 其他（照片、評論、`ai_usage_logs`、營運 log） | 見 THREAT_MODEL §7 的提案，待 owner 決定 | 尚未實作 |

設定：`DATA_RETENTION_DAYS`（1～3650，預設 365），見 `.env.example`。排程本身（cron、平台排程工作）
隨部署平台決定（THREAT_MODEL §9 Q7），目前沒有在 docker compose 裡設定。

## Account sync: favorites and capture sessions
Signed-in users get two things synced with the API (#39). Signed-out users stay fully local and the app makes no network calls for these features.

**Favorites** (`/api/v1/favorites`): the pose slug and the server-side creation time. Nothing else.

**Capture sessions** (`/api/v1/sessions`): uploaded once when a capture ends (only if at least one photo was taken). The upload contains exactly:
- `pose_slug`, `scene_slug`: which pose and scene were used (catalog identifiers, not free text);
- `started_at`, `ended_at`: when the capture started and ended;
- `photo_count`: how many photos were taken (a number; the photos themselves never leave the device);
- `used_countdown`: whether auto-countdown was on;
- `people_count`, `capture_mode`: fixed `1` and `tripod` for now;
- `client_session_id`: a random UUID so a retry does not create a duplicate.

A session upload never contains photos, video, frames, pose landmarks/keypoints, image-derived data, location, device identifiers or free text. The API rejects any other field (`422`), and the `sessions` table has no column for them.

Handling rules:
- Everything is filtered by the signed-in user; another user's rows are never returned (`404` for direct access).
- A failed upload does not affect capturing. The record waits in a local queue (at most 50) and is retried at the next app start or capture. Signing out clears the queue, so the next account never sends the previous account's records.
- These records are personal data (account-linked usage history). Capture sessions are deleted after `DATA_RETENTION_DAYS` (default 365, provisional) and on account deletion; favorites are deleted on account deletion (see 「帳號刪除」 and 「資料保存期限」 above).
- The sync code must not log tokens, slugs together with user identifiers, or request bodies.

## 同意與撤回（issue #37）

「我的 → 隱私與同意」列出兩個同意項目，各自可隨時開啟或撤回，變更立即生效：

| 項目 | 代碼（`purpose`） | 預設 | 撤回後的效果 |
|---|---|---|---|
| 裝置端姿勢辨識（即時姿勢教練） | `on_device_live_coach` | 關閉（首次進拍攝畫面前詢問） | 拍攝畫面不啟動 `PoseEstimator`、不載入 MediaPipe，因此不產生 MediaPipe 使用量 metrics；拍照照常可用。拍攝中撤回，辨識立即停止 |
| 雲端照片分析 | `cloud_photo_critique` | 關閉 | 目前沒有對應功能，只記錄選擇；功能上線前須再說明並徵求同意 |

**同意畫面何時出現**（`on_device_live_coach`）：沒有紀錄、紀錄的政策版本與目前版本不同（同意或拒絕都算），或使用者在
「我的」撤回過。在同意畫面按「不同意」也會寫入紀錄（`source: prompt`），之後只用手動拍攝並顯示「即時教練已關閉」，
不會重複詢問，直到政策版本更新；之後可在「我的」重新同意。在「我的」撤回（`source: settings`）後再進拍攝畫面會再詢問一次。

**本機紀錄**：每個項目存最近一次決定，欄位為 `purpose`、`granted`、`policyVersion`、`recordedAt`（本機時間，UTC ISO-8601）、
`source`（`prompt` 同意畫面／`settings` 我的頁；舊版紀錄沒有此欄位，視為 `settings`），
存在 shared_preferences（key：`posego.consent.<purpose>`）。沒有紀錄代表使用者還沒做過選擇，套用預設值；
紀錄格式損毀時視為沒有紀錄。「撤回」永遠有效；舊政策版本的「同意」在政策版本更新後失效，回到預設值，需重新取得。
這份本機紀錄只是使用者設定，不等於伺服器端的法律舉證紀錄：#40 接上 API 後，由 `ConsentStore` 介面的另一個實作把決定
同步到 `consent_records`（欄位設計見 THREAT_MODEL §6），伺服器時間為準。

**無障礙設定**（語音提示、觸覺回饋、大字模式）只存本機的開關，不含個人資料，不上傳。

**隱私政策連結**：「我的 → 關於 → 隱私政策」在瀏覽器開啟 `POSEGO_PRIVACY_POLICY_URL`（建置時以 `--dart-define` 設定；
未設定時指向本 repo 的 `docs/DATA_PRIVACY_SECURITY.md`）。正式的隱私政策網址待 owner 決定。

## 照片資訊與拍攝位置（issue #87）

- 拍下的 JPEG 由相機套件寫入相機型號、方向、曝光等 EXIF；App 另補 `Software=PoseGo` 與拍攝時間（`NativeExifMetadataWriter`）。
- GPS 經緯度、海拔與時間只在使用者同意「照片寫入拍攝位置」（`ConsentPurpose.photoLocation`，預設關閉）後寫入；第一次拍照前以對話框詢問一次，之後可在「我的」開關。開啟後才向系統要「使用 App 期間」的定位權限（`GeolocatorLocationProvider`）。
- 位置只存在照片檔裡（私有目錄與使用者自己存進相簿的副本），不寫進拍攝 session 紀錄，不上傳；`CaptureSessionRecord` 不含任何位置欄位。
- 取位置最多等 2 秒，取不到或沒有權限就不寫 GPS，其餘資訊照寫；EXIF 寫入失敗不影響拍照。

## 登入（issue #64、#95）

- 後端接受 Google 與 Apple 的 ID token（OIDC）。依 token 的 `iss` 選提供者，只用該提供者在設定中的 JWKS 驗簽章；
  `iss` 不在設定裡的 token 在發出任何網路請求前就回 401。
- 使用者以 (正規 issuer, `sub`) 識別（`users.auth_issuer`＋`users.auth_subject`），同一個人用 Google 與 Apple 登入是兩個帳號。
- 後端**不存** token 裡的 email 與姓名：`users.email`、`users.display_name` 維持空白。名稱與 email 只存在 App 本機的帳號資料。
- 同意紀錄的 `subject_ref` 仍是 `HMAC-SHA256(CONSENT_SUBJECT_KEY, sub)`，不含 issuer（理由見 THREAT_MODEL §6.2）。
- owner 要做的設定：
  - **Google Cloud Console**：設定 OAuth 同意畫面；建立 iOS（bundle id）、Android（package name＋簽章 SHA-1）、
    Web 三個 client。App 的 `serverClientId` 設成 Web client，ID token 的 `aud` 就是 Web client ID，
    後端 `OIDC_AUDIENCE` 填 Web client ID（需要時用逗號再加 iOS client ID）。
  - **Apple Developer**：在 App ID 開啟 Sign in with Apple capability。只做驗證不需要任何 secret，
    `OIDC_APPLE_AUDIENCE` 填 bundle id。
- 尚未處理（THREAT_MODEL §9 Q10～Q13）：Apple token 只有約 10 分鐘效期、刪除帳號時撤銷 Apple 授權（上架前必須）、
  登入 nonce 防重放、本機同時接受開發金鑰與 Google。

## 訂閱資料（issue #96）

- 會員訂閱走 App Store／Google Play 內購，付款資料（信用卡、帳單地址等）只在商店，PoseGo 拿不到也不存。
- App 把商店給的收據（Apple：StoreKit 2 交易 JWS；Google：購買 token）送到 `POST /api/v1/subscriptions/verify`，
  伺服器向商店確認後只存：平台、product id、original transaction id、狀態（active／grace／expired／revoked）、
  環境（production／sandbox）、到期日、最後驗證時間。
- 收據原文與購買 token 不存進資料庫，也不寫進 log；log 只記平台、product id 與 original transaction id。
- 同一筆商店交易只綁一個 PoseGo 帳號，其他帳號送同一筆交易回 409。
- App 在 shared_preferences 快取目前會員狀態（是否有效、方案、到期日、平台），離線時最多沿用到「到期日＋72 小時」。
- 刪除帳號時 `subscriptions` 隨帳號一併刪除；**但商店的自動續訂不會因此停止**，App 與隱私政策要提醒使用者
  自己到 App Store／Google Play 的訂閱管理取消。
- 續訂與退款的伺服器通知（App Store Server Notifications V2、Google RTDN）尚未接上，目前要等 App 下次送收據時才會更新。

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
- optional product-improvement data contribution (off by default),
- on-device live pose coach, if the owner decides that MediaPipe usage metrics require prior consent (see above). The app already lets users withdraw it and keeps a local record (see 同意與撤回).

## Incident response
Define breach triage, containment, notification decision process, credential rotation and evidence preservation before public launch.
