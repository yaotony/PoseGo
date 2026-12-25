# Build Matrix

記錄 Phase 0 實際建置與測試過的工具版本。升級任何一項都要透過 PR，並更新本表。

最後更新：2026-12-25（issue #8，Flutter app shell）

## Flutter／Dart

| 項目 | 版本 | 備註 |
|---|---|---|
| Flutter | 3.47.6（stable，framework revision `5fc346839b`） | 以 FVM 固定，見 `mobile/.fvmrc` |
| Dart | 3.13.5 | 隨 Flutter 附帶 |
| DevTools | 2.60.0 | 隨 Flutter 附帶 |
| FVM | 4.4.0（Homebrew） | |

> 寫這份文件時 FVM 列出的最新 stable 為 3.50.4（2026-12-21）。本專案先固定在本機已驗證的 3.47.6，升級另開 issue。

## iOS

| 項目 | 版本 | 備註 |
|---|---|---|
| macOS | 26.6.2（25G83） | Apple Silicon |
| Xcode | 26.4（17E192） | |
| Swift | 6.3 | |
| iOS 最低版本 | 15.0 | `IPHONEOS_DEPLOYMENT_TARGET` |
| 外掛整合 | Swift Package Manager | Flutter 3.47 預設；專案沒有 Podfile |
| CocoaPods | 1.16.2 | 本機有安裝，目前未使用 |

## Android

| 項目 | 版本 | 備註 |
|---|---|---|
| Android SDK | `/opt/homebrew/share/android-commandlinetools`（Homebrew command line tools） | platform android-37.0、build-tools 36.0.0 |
| compileSdk | 37 | permission_handler_android 13.x 要求，見 `mobile/android/app/build.gradle.kts` |
| targetSdk／minSdk | 36／24 | 沿用 Flutter 3.47.6 預設值 |
| NDK | 28.2.13676358 | Flutter 預設值 |
| Android Gradle Plugin | 9.1.0 | |
| Kotlin | 2.4.0 | |
| Gradle | 9.3.1 | |
| JDK | Temurin 17.0.18 | Flutter 設定的 JDK（`flutter config --jdk-dir`） |

本機 `flutter doctor` 顯示「Some Android licenses not accepted」，不影響下列建置。CI 尚未建立（由後續 issue 補上），Android 與 iOS 建置目前只有本機結果。

## 實測結果（2026-12-25，本機）

| 指令（在 `mobile/` 執行） | 結果 |
|---|---|
| `fvm flutter analyze` | No issues found |
| `fvm flutter test` | 14 個測試全部通過 |
| `fvm flutter build ios --no-codesign --debug` | 成功，`build/ios/iphoneos/Runner.app` |
| `fvm flutter build ios --no-codesign --release` | 成功（16.2MB） |
| `fvm flutter build apk --debug` | 成功，`build/app/outputs/flutter-apk/app-debug.apk` |
| `fvm flutter build apk --release` | 成功（49.2MB；仍用 debug 簽章，正式簽章待設定） |

## 尚未驗證

- 實機安裝與執行（iOS 需簽章；Android 未接實機）。
- iOS 模擬器與 Android 模擬器上的手動操作。
- CI 上的建置與測試。

## AI spike（`spike/pose_landmarker/`，issue #10）

獨立 Flutter 專案，使用同一個 Flutter 3.47.6（`spike/pose_landmarker/.fvmrc`），不影響 `mobile/`。

| 項目 | 版本 | 備註 |
|---|---|---|
| `mediapipe_vision` | 0.7.0 | Google 官方套件，釘選 MediaPipe runtime 1.4.0 |
| `camera` | 0.12.2 | |
| Android minSdk | 28 | `mediapipe_vision` 要求；`mobile/` 仍為 24 |
| iOS 最低版本 | 15.0 | |

實測結果（2026-12-25，本機，在 `spike/pose_landmarker/` 執行，模型先以 `tool/download_models.sh full heavy` 準備）：

| 指令 | 結果 |
|---|---|
| `fvm flutter analyze` | No issues found |
| `fvm flutter test` | 32 個測試全部通過 |
| `fvm flutter build apk --debug` | 成功 |
| `fvm flutter build apk --release` | 成功（151.7MB，含三種 ABI 與 lite／full／heavy 三個模型）；權限只有 `CAMERA` |
| `fvm flutter build ios --no-codesign --debug` | 成功 |
| `fvm flutter build ios --no-codesign --release` | 成功（86.8MB，含三個模型） |
