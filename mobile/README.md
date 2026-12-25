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
│   └── theme/                # AppTheme 與 PoseGoPalette（ThemeExtension）
├── core/
│   ├── camera/               # CameraService、CameraPermissionGateway 與 stub
│   ├── pose/                 # PoseEstimator 與 stub
│   └── di/                   # AppServices 與 AppServicesScope
├── features/                 # 各畫面：home、gallery、pose_detail、capture、favorites、me、shell
├── shared/widgets/           # 共用元件
└── l10n/                     # app_zh.arb（範本，zh-TW）、app_en.arb
```

## 路由

| 路徑 | 畫面 |
|---|---|
| `/` | 首頁（分頁） |
| `/gallery` | 姿勢圖鑑，空狀態（分頁） |
| `/favorites` | 收藏，空狀態（分頁） |
| `/me` | 我的（分頁） |
| `/pose/:id` | 姿勢詳情，空狀態（全螢幕） |
| `/capture/onboarding` | 腳架拍攝 onboarding 三步（全螢幕） |
| `/capture/permission` | 相機權限說明，按下「允許相機」才請求（全螢幕） |

底部分頁列五個項目：首頁、圖鑑、拍攝（中央，開啟 `/capture/onboarding`）、收藏、我的。
