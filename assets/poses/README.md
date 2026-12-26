# 姿勢示範照

本目錄的照片全部為 AI 合成（Gemini，2026-12-25），僅供設計稿與開發期假資料使用；每張附 `.png.json` 標註來源與提示詞。上架前必須以原創或合法授權的真人示範照替換。`thumb/` 為設計稿用縮圖。

## 姿勢目錄與新增示範照（#52）

- `catalog.json` 共 416 式（8 場景 × 女 20、男 20、2 人 6、3 人以上 4；多人姿勢 `gender` 為 `any`、`people` 為 2 或 3，slug 為 `<場景>-duo-*`、`<場景>-group-*`，#101；另有 `gesture` 手勢場景 16 式，`people` 為 2 或 3、slug 為 `gesture-*`、帶 `tags: ["gesture"]`，#103），是姿勢清單的唯一依據；改完執行 `python3 assets/poses/tool/validate_catalog.py` 檢查，再執行 `python3 mobile/tool/poses/gen_pose_catalog.py` 同步 App 的 Dart 常數。
- 新示範照依 `pose` 描述產生，存成 `assets/poses/<slug>.png`，附 `<slug>.png.json` 標註來源與提示詞。
- 執行 `python3 mobile/tool/poses/sync_pose_assets.py` 把已到的圖壓縮進 App（3.0x 最長邊 1080、1x 最長邊 360，JPEG 品質 75）；還沒到的圖 App 會顯示佔位。

