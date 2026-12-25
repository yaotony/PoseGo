# 示範照（合成）

本目錄的照片全部為 AI 合成（Gemini，2026-12-25），僅供開發期假資料與設計驗收使用，
不是真人實拍。上架前必須以原創或合法授權的真人示範照替換。

- 32 張，對應 repo 根目錄 `assets/poses/catalog.json` 的 32 個 slug（8 場景 × 女 2、男 2）；
  原圖與提示詞在根目錄 `assets/poses/<slug>.png` 與同名 `.png.json`。
- `<slug>.jpg` 是 240×360 縮圖（來自根目錄 `assets/poses/thumb/`），Flutter 在 1x、2x 螢幕使用。
- `3.0x/<slug>.jpg` 是 832×1248 原圖（根目錄的 `.png` 實際是 JPEG 資料，改名為 .jpg 未重新壓縮），
  Flutter 在 3x 螢幕自動改用；腳架拍攝畫面的預覽 placeholder 也用海邊回眸這張。
- `pubspec.yaml` 宣告整個 `assets/poses/` 目錄，新圖放進來就會打包。
- 同步方式：`python3 mobile/tool/poses/sync_pose_assets.py`（可加 `--from <目錄>` 指定來源），
  會列出缺圖的 slug；App 端缺圖時顯示貼紙填色的骨架佔位，不會崩潰。
- 程式裡的姿勢資料在 `lib/shared/poses/pose_catalog.dart`（由 `test/pose_catalog_test.dart`
  比對 catalog.json），畫面上的示範照一律標示為合成示意。
- `references/<slug>.json` 是即時教練的參考姿勢（關節角度目標與人工審核紀錄），
  格式與審核流程見 `docs/COACH_REFERENCE_POSES.md`；只有 `reviewed: true` 的姿勢會出修正提示。
