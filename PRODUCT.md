# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

（owner 2026-12-25 決定：iOS 與 Android 使用同一套品牌外觀，由 Flutter 自訂主題實作；只有安全區、返回手勢等原生行為各自跟隨系統，視覺語言不分平台。）

## Stack

Flutter（Material 3 基底、自訂主題）、FastAPI 後端。既有決定，見 docs/TECHNICAL_DECISIONS.md。

## Users

主要：18–30 歲的旅遊者與社群創作者，常發 Instagram、Threads、小紅書，出遊時想拍全身照卻不知道怎麼擺姿勢；多數情況是一個人或一小群人，把手機架在腳架上後走進畫面。
次要（已確認的 persona）：情侶與朋友群、家庭與團體。

## Product Purpose

姿拍 PoseGo 是 AI 智慧拍照姿勢教練：讓不會擺姿勢的人，也能輕鬆拍出好照片。使用者依人數、場景、風格瀏覽姿勢卡，看真人示範與骨架圖，把手機放上腳架，依畫面引導對齊姿勢，收到即時修正提示後倒數連拍，再挑選、儲存或主動上傳。
成功的定義：使用者第一次用就拍出一張自己願意發出去的照片。

## Positioning

即時姿勢教練在手機端用確定性的幾何比對完成，不上傳即時影像；雲端 AI 只在使用者主動要求時介入（場景理解、照片評論）。分數只代表姿勢匹配、構圖與技術品質，永遠不評斷外貌或身材。

## Operating Context

戶外為主：海邊、山上、城市街頭、花園、咖啡廳、地標、室內。手機架在腳架上，使用者距離手機兩到四公尺，常在強光或逆光下看螢幕，要在遠處讀懂倒數與修正提示。單手操作、站著操作、趕時間。

## Capabilities and Constraints

- 主要流程：選人數（1、2、3、4、5+）→ 選場景（海邊、山、城市、花園、咖啡廳、地標、室內、其他）→ 選風格（自然、浪漫、朋友、家庭、俏皮、時尚）→ 瀏覽推薦姿勢卡 → 姿勢詳情（分身體部位的指示、相機擺位、構圖提示、安全注意）→ 腳架設置引導 → 對齊與即時修正 → 倒數（3／5／10 秒）或穩定後自動倒數 → 連拍 → 檢視、可選雲端評論 → 儲存或主動上傳。
- P0 功能：姿勢圖鑑瀏覽／搜尋／篩選（人數、場景、風格、難度、相機角度）、收藏與最近使用、相機權限引導與腳架設置、相機預覽含格線、計時器、連拍、手動快門、單人姿勢辨識與模板比對、少量已驗證姿勢的教練提示、同意與隱私設定。
- 手動快門與取消永遠可用；AI 失效時拍照功能不中斷。
- 預設繁體中文（zh-TW），架構支援英文等語系。
- 無障礙：大控制項、字幕、觸覺回饋、可關閉的語音提示。
- 隱私：即時影像只在裝置端處理；上傳必須使用者主動並同意；不用使用者照片訓練模型。
- 術語：姿勢卡（pose card）、姿勢圖鑑（gallery）、腳架模式（tripod mode）、即時修正（coaching prompt）、連拍（burst）。
- 未決定：付款方式、Admin console 外觀、Bluetooth 遙控快門。

## Brand Commitments

- 中文名稱「姿拍」、英文名稱「PoseGo」，正式寫法「姿拍 PoseGo」。
- 品牌延伸名稱：PoseGo AI Coach、PoseGo Gallery、PoseGo Camera、PoseGo Pro。
- owner 2026-12-25 指定的視覺方向（具約束力）：年輕風、繽紛多色彩。不要兒童感（糖果色加卡通圓滑），不要霓虹暗黑電競風。
- owner 2026-12-25 選定視覺方向：「行李箱貼紙」（天空藍地面、白邊模切貼紙姿勢卡、每張一個飽和色、紅色保留給快門）。方向合約見 .impeccable/surfaces/ 的 mobile/app brief；版本稿 https://claude.ai/artifact/NSFz2M8udyxjcWP4BW7g8C
- 尚無 logo、字型、色票等既有資產。

## Evidence on Hand

- 產品與技術文件：docs/PRODUCT_SPEC.md、docs/TECHNICAL_DECISIONS.md、docs/DATA_PRIVACY_SECURITY.md。
- 資料結構：database/001_initial_schema.sql、openapi/openapi.yaml。
- 尚無真人示範照片、骨架圖、使用者見證或截圖；設計稿中的姿勢與照片一律為示意，需標註合成。

## Product Principles

1. 遠處也讀得懂：倒數、提示與狀態要在兩到四公尺外、強光下一眼辨識。
2. 教練不是評審：所有回饋都是可執行的調整，不是分數排名或外貌評價。
3. 手動永遠可用：AI 是加分，不是門檻。
4. 本機優先：隱私是預設，不是選項。
5. 鼓勵嘗試：介面讓不會擺姿勢的人敢於站進畫面。

## Accessibility & Inclusion

大控制項、字幕、觸覺回饋、可關閉語音提示；強光下可讀的對比；不以年齡、性別、體型做任何評分或分類。
