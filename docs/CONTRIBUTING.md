# 貢獻指南

## 流程

1. 每個 bug 或功能都先開 GitHub issue（可使用 `.github/ISSUE_TEMPLATE/` 的範本），內文要有驗收條件與一行 `影響範圍：`。
2. 從 `main` 切分支，分支名稱建議 `issue-<編號>` 或 `<type>/<簡述>`。
3. 開 PR 時使用 PR 範本，描述含 `Closes #<編號>`、測試方式與影響範圍。
4. 合併前所有 checks 必須通過，採 squash merge。

## Conventional Commits

格式：

```text
<type>(<scope>)<!>: <說明>

<內文，可選>

<footer，可選，例如 BREAKING CHANGE: ... 或 Closes #3>
```

- `type` 必須是下列之一：

| type | 用途 |
| --- | --- |
| `feat` | 新功能 |
| `fix` | 修正 bug |
| `docs` | 只改文件 |
| `style` | 不影響邏輯的格式調整 |
| `refactor` | 重構，非新功能亦非修 bug |
| `perf` | 效能改進 |
| `test` | 新增或調整測試 |
| `build` | 建置系統、依賴、Docker |
| `ci` | CI 設定 |
| `chore` | 其他雜項 |
| `revert` | 還原先前 commit |

- `scope` 可選，例如 `backend`、`database`、`docs`、`app`。
- 說明用祈使語氣、不加句號，建議 72 字元內。
- 破壞性變更在 type 後加 `!`，或在 footer 寫 `BREAKING CHANGE:`。

範例：

```text
feat(backend): 新增 /api/v1/poses 列表端點
fix(database): 修正 pose_assets 索引名稱衝突
docs: 補上版本策略說明
feat(api)!: 移除 v0 的 meta 欄位
```

## 版本策略（SemVer）

採 [Semantic Versioning 2.0.0](https://semver.org/lang/zh-TW/)：`MAJOR.MINOR.PATCH`。

- `MAJOR`：不相容的 API 或資料格式變更（對應 `!` 或 `BREAKING CHANGE`）。
- `MINOR`：向下相容的新功能（對應 `feat`）。
- `PATCH`：向下相容的修正（對應 `fix`、`perf`）。
- `0.y.z` 為初期開發階段，API 尚不保證穩定；正式上架前維持 `0.x`，首個公開 release 為 `1.0.0`。
- 預先發布版本用 `-rc.1`、`-beta.1` 後綴，例如 `1.0.0-rc.1`。
- Git tag 格式為 `v<版本>`，例如 `v0.2.0`。
- 後端 API 版本由 URL 前綴 `/api/v1` 表示，只在不相容變更時升到 `/api/v2`，與套件 SemVer 各自管理。
- 行動 App 的 build number 單調遞增，`版本名稱` 與上述 SemVer 一致。

## 不得提交的內容

`.env`、憑證與金鑰（`*.pem`、`*.p12`、`*.jks`、`*.keystore`）、照片與使用者媒體、相機畫面。詳見 `.gitignore` 與 `AGENTS.md`。
