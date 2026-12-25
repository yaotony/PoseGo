---
version: 1
slug: "mobile-app"
primary_target: "mobile/app"
related_targets: []
---

# Surface brief: 姿拍 PoseGo 手機 App（姿勢圖鑑首頁、姿勢詳情、腳架拍攝、收藏、我的）

- Scope: Flutter App 全部消費者畫面；首批為姿勢圖鑑首頁與腳架拍攝。
- Mode: Operate（使用者在完成一件事：挑姿勢、架腳架、拍到照片）。
- Audience: 18–30 歲旅遊者與社群創作者；戶外、強光、距手機 2–4 公尺、單手。
- Job: 三步選好人數／場景／風格，挑一張姿勢卡，對齊後倒數連拍。
- Proof: 示意骨架與姿勢名稱為合成內容；真人示範照待提供。
- Constraints: 年輕、繽紛多彩；不要兒童感、不要霓虹暗黑；手動快門永遠可用；分數不評外貌；zh-TW 優先；大控制項、可關閉語音。
- Decision (owner 2026-12-25): 第一手的 B「行李箱貼紙」（IMPECCABLE'S PICK），擊敗同手的 A 音樂祭通行證與第二手的 D 田徑跑道、E 底片盒。Artifact: https://claude.ai/artifact/NSFz2M8udyxjcWP4BW7g8C

## Direction contract

- **THESIS:** 每個姿勢是一張可以撕下來貼上的旅行貼紙；App 是使用者的行李箱。拒絕的類別預設：白底照片格加一個重點色的相機 App。
- **OWN-WORLD:** 天空藍地面（#9EDCFF 系）配深墨紫黑字（#1F1A2E）；貼紙為白色模切邊（5px 白邊、16px 圓角、軟陰影、±3–6° 旋轉），每張一個飽和填色（紅 #FF4747、黃 #FFD93D、薄荷 #33D6A6、葡萄紫 #8A5CFF、珊瑚 #FF7A59），紅色保留給主要動作（快門、拍攝入口）。字型：Noto Sans TC 900 中文顯示、Archivo 窄體大寫英文規格字。控制項是標準的底部分頁列、chip、分段計時器，以貼紙材質重繪。
- **STORY:** 使用者打開 App 看到今天要去哪裡的提問與一疊姿勢貼紙，理解「挑一張就能拍」；按貼紙看示範，架好腳架後照畫面骨架站好，看到紅／綠貼紙提示修正，倒數後拿到照片；收藏等於把貼紙貼進自己的行李箱。
- **FIRST VIEWPORT:** 390×844。頂部左貼紙式 logo、右搜尋鈕；大標「今天去哪裡？撕一張姿勢貼紙」；下方一排篩選 chip（人數、場景、風格為彩色貼紙，其餘白色）；主體為四張交錯旋轉的姿勢貼紙堆（骨架示意加姿勢名與規格）；底部白色圓角浮動分頁列，中央紅色相機鈕凸起為主要動作。拍攝畫面：預覽全幅、黃色骨架導引、右上黃色圓形倒數貼紙、左下紅／綠修正貼紙、底部白色圓角控制列含 3／5／10 秒分段與紅色快門。
- **FORM:** 行李箱貼紙，第一手 grounded 清單第 1 位（IMPECCABLE'S PICK），seed:e1a7f613af34b176。借來的紀律：飽和色只出現在可按的東西上；修正提示停留到做到為止；黃色只留給「現在這一步」。
- **FINISH:** "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"

## Open decisions
- Logo 與貼紙圖樣的正式繪製（目前為文字 logo）。
- 真人示範照的裁切方式（建議去背後貼在貼紙填色上）。
- 深色模式是否提供（戶外強光優先淺色，夜間場景待評估）。
