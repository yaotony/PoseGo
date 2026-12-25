# 示範照（合成）

本目錄的照片全部為 AI 合成（Gemini，2026-12-25），僅供開發期假資料與設計驗收使用，
不是真人實拍。上架前必須以原創或合法授權的真人示範照替換。

| 檔案 | 姿勢 | 來源 |
| --- | --- | --- |
| `beach-look-back.jpg` | 海邊回眸 | `assets/poses/beach-look-back.png`（提示詞見同名 `.png.json`） |
| `wall-arms-up.jpg` | 靠牆張手 | `assets/poses/wall-arms-up.png` |
| `street-walk-turn.jpg` | 街頭回頭走 | `assets/poses/street-walk-turn.png` |
| `cafe-hair-tuck.jpg` | 撥髮側站 | `assets/poses/cafe-hair-tuck.png` |

- 根目錄的 `.jpg` 是 240×360 縮圖（`assets/poses/thumb/`），Flutter 在 1x、2x 螢幕使用。
- `3.0x/` 是 832×1248 原圖（原檔副檔名為 .png，實際為 JPEG 資料，改名為 .jpg 未重新壓縮），Flutter 在 3x 螢幕自動改用；腳架拍攝畫面的預覽 placeholder 也用這張。
- 程式裡的對應在 `lib/shared/demo/demo_poses.dart`，畫面上的資料一律標示為合成示意。
