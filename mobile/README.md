# 姿拍 PoseGo — Flutter App

安裝、執行、測試與建置步驟見 repo 根目錄 [README.md](../README.md) 的「Mobile app（Flutter）」段落；工具版本見 [docs/BUILD_MATRIX.md](../docs/BUILD_MATRIX.md)。

## 目錄

```text
lib/
├── main.dart                 # 進入點，注入 AppServices.shell()
├── app/
│   ├── posego_app.dart       # MaterialApp.router、語系、主題
│   ├── app_router.dart       # go_router 路由
│   ├── routes.dart           # 路由路徑常數
│   ├── screen_keys.dart      # 各畫面根節點 key（測試用）
│   └── theme/                # AppTheme、PoseGoPalette、PoseGoType（ThemeExtension）與間距／圓角／陰影 token
├── core/
│   ├── account/              # AccountService：刪除帳號（伺服器＋本機資料）
│   ├── api/                  # PoseGoApiClient（收藏、session、同意、刪帳號）、PoseApiClient（姿勢圖鑑 API，http）與 API JSON ↔ Pose 映射
│   ├── auth/                 # AuthSession：登入狀態與 token 來源（目前只有記憶體實作）
│   ├── camera/               # CameraService、camera 套件 adapter、權限 gateway 與 stub
│   ├── consent/              # ConsentStore（本機）與 SyncedConsentStore（登入後同步雲端用途）
│   ├── collection/           # PoseCollectionStore（本機）與 SyncedPoseCollectionStore（登入後同步）
│   ├── sync/                 # 拍攝 session 記錄與補送 queue
│   ├── capture/              # CaptureOnboardingStore、PhotoStore（App 私有目錄的照片）、GalleryAccess（存進系統相簿，gal 套件）
│   ├── pose/                 # PoseEstimator、stub 與 MediaPipe adapter（相機畫面來源、模型接縫、BlazePose 拓撲）
│   ├── licenses/             # 授權頁補充條目（MediaPipe NOTICE、模型授權）
│   └── di/                   # AppServices 與 AppServicesScope
├── features/                 # 各畫面：home、gallery、pose_detail、capture、favorites、me、shell
├── shared/
│   ├── widgets/              # StickerCard（貼紙材質）、PoseGoLogo 等共用元件
│   └── poses/                # Pose 模型、本機 catalog、PoseSourceController（本機／API 來源與離線退回）、篩選與貼紙元件
└── l10n/                     # app_zh.arb（範本，zh-TW）、app_en.arb
assets/
├── fonts/                    # Noto Sans TC 子集、Archivo 窄體（SIL OFL 1.1），見 assets/fonts/README.md
├── licenses/                 # MediaPipe NOTICE（gzip）、OpenCV carotene notices、姿勢模型授權
├── mediapipe/                # Pose Landmarker lite 模型（tool/fetch_pose_model.sh 下載，不進版控）
└── poses/                    # AI 合成示範照，見 assets/poses/README.md
tool/fonts/build_fonts.py     # 重建字型子集
tool/fetch_pose_model.sh      # 下載並驗證姿勢模型（建置前執行一次）
tool/update_third_party_notices.sh  # 升級 mediapipe_vision 後更新 assets/licenses/
```

## 帳號同步（#39）

- 未登入：收藏只存本機，不碰網路。
- 同意（#40）：登入後「雲端照片分析」的同意與撤回寫到 `/api/v1/consents`（`SyncedConsentStore`，本機先生效、失敗補送）；「即時姿勢教練」只存本機。
- 刪除帳號（#40）：「我的 → 帳號 → 刪除帳號」兩步確認；登入時先呼叫 `DELETE /api/v1/me`，成功後清本機收藏、最近看過、同意紀錄並登出（`AccountService`）；未登入只清本機。
- 登入後：收藏雙向同步（衝突以伺服器時間較新者為準，規則見 `synced_pose_collection_store.dart`）；拍攝結束上傳 session metadata（姿勢、場景、時間、張數、是否用自動倒數，不含照片與關鍵點），失敗時留在本機 queue，下次啟動補送。
- 目前沒有登入畫面。開發時用 `--dart-define` 指定 API 位址與假 token（release build 會忽略 token）：

```bash
cd mobile
fvm flutter run \
  --dart-define=POSEGO_API_BASE_URL=http://10.0.2.2:8000/api/v1 \
  --dart-define=POSEGO_DEV_TOKEN="$(cd ../backend && uv run python -m scripts.dev_auth token --sub alice)"
```

  token 的簽發方式見 `backend/scripts/dev_auth.py`。沒有 `POSEGO_API_BASE_URL` 就完全不同步。
- 之後接 OIDC 登入畫面時，實作 `AuthSession`（token 放 Keychain／Keystore、處理 refresh）注入 `AppServices` 即可，同步與上傳程式不用改。

視覺規則（色票、字型、貼紙元件、狀態色）見 repo 根目錄 [DESIGN.md](../DESIGN.md)。

## 路由

| 路徑 | 畫面 |
|---|---|
| `/` | 首頁（分頁） |
| `/gallery` | 姿勢圖鑑，空狀態（分頁） |
| `/favorites` | 收藏，空狀態（分頁） |
| `/me` | 我的（分頁） |
| `/pose/:id` | 姿勢詳情，空狀態（全螢幕） |
| `/capture/onboarding` | 腳架拍攝 onboarding 三步（全螢幕） |
| `/capture/permission` | 相機權限說明，按下「允許相機」才請求；允許後可進入拍攝（全螢幕） |
| `/capture/session?pose=<id>` | 腳架拍攝畫面（靜態 UI，不接相機；全螢幕） |

底部分頁列五個項目：首頁、圖鑑、拍攝（中央凸起的紅色相機鈕）、收藏、我的。相機鈕在走完 onboarding 前開啟 `/capture/onboarding`，走完後直接開啟 `/capture/session`（目前只記在記憶體）。onboarding 最後一步：相機已允許就進 `/capture/session`，否則進 `/capture/permission`。

## 姿勢資料來源（本機 catalog／API）

圖鑑、首頁、詳情與拍攝畫面共用 `PoseSourceController`（`PoseSourceScope`）。

- 預設讀本機 catalog（`PoseCatalog`，320 式，與 `assets/poses/catalog.json` 一致），離線也能用。後端 seed 目前只有其中 32 式（`backend/app/data/poses.json`），API 模式下圖鑑只會有這 32 式。
- 「我的」頁的「雲端姿勢資料」開關打開後改讀後端 `GET /poses`、`GET /poses/{poseId}`（公開端點，不需登入）。載入中顯示進度；連不上時退回本機 catalog，並在圖鑑／首頁／詳情頂部提示，可「重試」或「關閉」。
- 兩個來源都映射成同一個 `Pose`：API 的 `intermediate` 對應 `mid`、未知場景歸到「其他」、`styles` 取第一個認得的風格；列表沒有相機角度與貼紙填色，本機 catalog 有的姿勢（slug 相同）沿用本機的值；API 的文案放在 `Pose.copy`（只有繁體中文，英文語系優先用本機英文文案）。示範照一律依 `slug` 取 App 內建的圖。
- API 根網址：`flutter run --dart-define=POSEGO_API_BASE_URL=http://10.0.2.2:8000/api/v1`（預設 `http://localhost:8000/api/v1`；Android 模擬器用 10.0.2.2 指到主機）。Android release 與 iOS 對明碼 HTTP 有限制，正式環境用 HTTPS。
- 測試：`test/pose_api_client_test.dart`（http 以 MockClient）、`test/pose_source_test.dart`（來源狀態）、`test/pose_source_screens_test.dart`（假 client 的 widget test）。

## 登入設定（Apple／Google，issue #95）

登入畫面在 `lib/features/me/sign_in_screen.dart`（路由 `/me/sign-in`），向第三方取得 ID token 的邏輯在 `lib/core/auth/sign_in_provider.dart`。repo 內不放任何 client id 或 secret，都由建置參數與 Xcode 設定帶入。

- **Google client id**：建置時帶 `--dart-define=POSEGO_GOOGLE_CLIENT_ID=<iOS OAuth client id>`；後端驗證 ID token 的 audience（web client id）用 `--dart-define=POSEGO_GOOGLE_SERVER_CLIENT_ID=<web client id>`。client id 由 owner 在 Google Cloud Console 建立（見 #64）。Android 另需 SHA-1 簽章指紋登錄在同一個 Cloud Console 專案。
- **iOS URL scheme**：Google 登入要在 `ios/Runner/Info.plist` 加上 reversed client id 的 URL scheme（client id `123-abc.apps.googleusercontent.com` 的 reversed 為 `com.googleusercontent.apps.123-abc`）。拿到 client id 後再加，不要提交真實值到公開 repo：

  ```xml
  <key>CFBundleURLTypes</key>
  <array><dict><key>CFBundleURLSchemes</key>
    <array><string>com.googleusercontent.apps.&lt;你的 client id 前段&gt;</string></array>
  </dict></array>
  ```

- **Apple capability**：`ios/Runner/Runner.entitlements` 已含 `com.apple.developer.applesignin`。`project.pbxproj` 還沒指向它，需在 Xcode 開 Runner target，到 Signing & Capabilities 加「Sign in with Apple」（Xcode 會把 `CODE_SIGN_ENTITLEMENTS` 接上這個檔案；不要手改 pbxproj）。Apple Developer 後台的 App ID 也要啟用同一個 capability。Apple 登入只在 iOS 顯示，Android 先隱藏。
- **條款網址**：預設指向 repo 的 `docs/`，正式網址用 `--dart-define=POSEGO_TERMS_URL=<網址>`（隱私政策為 `POSEGO_PRIVACY_POLICY_URL`）。
- 後端目前只驗證 Google issuer；Apple 的 issuer（`https://appleid.apple.com`）與 JWKS 屬於 #64 與後端另一張票。

## 即時姿勢教練（MediaPipe）

拍攝畫面以裝置上的 MediaPipe Pose Landmarker 畫即時骨架（issue #31）。建置前先下載模型：

```bash
cd mobile
tool/fetch_pose_model.sh   # 約 5.8 MB，依官方釘選的 SHA-256 驗證後寫入 assets/mediapipe/
```

沒有模型也能建置與拍照，只是拍攝畫面會顯示「即時教練暫停」。Android 最低 API 28、iOS 模擬器只支援 arm64；
支援與降級規則見 [docs/BUILD_MATRIX.md](../docs/BUILD_MATRIX.md)，MediaPipe 使用量 metrics 的告知與關閉方式見
[docs/DATA_PRIVACY_SECURITY.md](../docs/DATA_PRIVACY_SECURITY.md)。

## CI

workflow：`.github/workflows/mobile-ci.yml`，在 `mobile/` 或該 workflow 變更的 pull request 與 push to main 觸發，不使用 secrets。

| Job | Runner | 內容 |
|---|---|---|
| `analyze-test` | ubuntu | `dart format --output=none --set-exit-if-changed .`、`flutter analyze --fatal-infos --fatal-warnings`、`flutter test`，任一失敗即紅燈 |
| `build-android` | ubuntu（Temurin 17） | `tool/fetch_pose_model.sh` 後 `flutter build apk --debug`，debug APK 以 artifact 保留 7 天 |
| `build-ios` | macos-15 | `tool/fetch_pose_model.sh` 後 `flutter build ios --no-codesign --debug` |

- Flutter 版本由 workflow 的 `FLUTTER_VERSION` 指定，每個 job 先檢查它與 `mobile/.fvmrc` 相同；升級時兩處一起改。
- pub cache 由 `subosito/flutter-action` 的 `cache` 處理，key 含 `pubspec.lock`。
- actions 一律以完整 commit SHA pin，版本寫在行尾註解。

本機重現同樣檢查：

```bash
cd mobile
fvm flutter pub get && dart format --output=none --set-exit-if-changed . \
  && fvm flutter analyze --fatal-infos --fatal-warnings && fvm flutter test
```
