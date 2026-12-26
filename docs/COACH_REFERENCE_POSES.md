# 參考姿勢與比對方式（即時教練，issue #36）

拍攝畫面把即時關鍵點（#31，裝置端 MediaPipe）與選定姿勢的**參考姿勢**比對，
在提示區顯示一條「現在這一步」的修正提示。文案規範見 docs/COACH_PROMPT_COPY.md。

## 原則

- **未經人工審核的參考姿勢不出提示**（docs/PRODUCT_SPEC.md Acceptance principles）：
  `reviewed: false` 或沒有參考檔的姿勢，拍攝時只畫即時骨架。
- **AI 失效時拍照不受影響**：即時教練暫停（模型載入失敗、執行中出錯、太慢）或被使用者
  關閉時，提示區顯示 #31 的暫停／關閉說明，不留舊提示；手動快門照常。
- **關鍵點不離開手機**：比對在裝置上進行；錄製工具產生的 JSON 只複製到這支手機的剪貼簿。

## 比對方式

實作在 `mobile/lib/core/pose/coach/`。依 docs/AI_SPIKE_REPORT.md §4.2 的建議，
**以正規化關節角度為主**，再用少量相對位置補足角度看不到的部分。

### 關節角度

2D 夾角 0–180 度，x 先乘上畫面寬高比（避免非正方形畫面壓扁角度）。

| 關節 | 夾角 | 意義 |
| --- | --- | --- |
| `leftShoulder`／`rightShoulder` | ∠手肘–肩–髖 | 手臂抬起的程度：0 貼著身體、90 平舉、180 舉到頭頂 |
| `leftElbow`／`rightElbow` | ∠肩–手肘–手腕 | 180 為手臂伸直 |
| `leftHip`／`rightHip` | ∠肩–髖–膝 | 180 為站直，約 90 為坐姿 |
| `leftKnee`／`rightKnee` | ∠髖–膝–踝 | 180 為膝蓋伸直 |

角度不受站的遠近、在畫面中的位置、身高與腿長影響，手機歪一點也不影響。

### 相對位置

以軀幹長（肩中點到髖中點）為單位，同樣不受遠近與身高影響，左右對稱。

| 代碼 | 量測 |
| --- | --- |
| `stance` | 兩腳踝的距離（雙腳打開多寬） |
| `hands` | 兩手腕的距離（雙手靠多近） |

### 選出一條提示

1. 每一項檢查算出偏差，除以該項容差（角度與距離因此可以互相比較）。
2. 左右鏡像：同時試「原本的左右」與「左右對調」兩種對應，取平均偏差較小的一種；
   要換邊時另一種必須好 20% 以上（避免提示在左手、右手之間跳）。`mirrorable: false`
   的姿勢只比原本的左右。
3. 量得到的項目少於 60%：提示「讓全身都進到畫面裡」。
4. 超出容差的項目中，偏差最大的一項就是提示；全部在容差內且每一項都量得到時顯示「姿勢到位」。

### 遲滯（避免閃爍）

| 參數（`CoachTuning`） | 值 | 作用 |
| --- | --- | --- |
| `confirm` | 250 ms | 新提示要連續出現這麼久才換上去 |
| `resolveScale` | 0.85 | 正在顯示的那一項要回到容差的 85% 以內才算做到 |
| `leaveMatchedScale` | 1.3 | 「姿勢到位」後任一項超過容差的 1.3 倍才離開 |
| `switchRatio` | 1.5 | 正在顯示的提示還沒做到時，別項要嚴重 1.5 倍以上才插隊 |
| `mirrorMargin` | 0.2 | 左右對應換邊的門檻 |
| `minVisibleFraction` | 0.6 | 量得到的項目低於這個比例時請使用者入鏡 |

數字是開發期起點，待實機量測後調整並記錄理由。

### 延遲

回饋延遲 ≈ 辨識一個畫面的時間 ＋ `confirm`（250 ms）。比對本身每個畫面只算十幾個夾角與距離，
在 UI isolate 同步執行；`mobile/test/core/pose_coach_test.dart` 以固定輸入量測 1000 個畫面，
要求總耗時低於 500 ms（2026-12-25 本機 macOS `flutter test` 實測平均約 0.006–0.01 ms／畫面）。
支援裝置上的端到端延遲（目標 p95 ≤ 500 ms，docs/AI_SPIKE_REPORT.md §4.3）**待 owner 實機量測**。

## 參考姿勢檔

路徑：`mobile/assets/poses/references/<slug>.json`（`pubspec.yaml` 宣告整個目錄）。
`<slug>` 必須是 `assets/poses/catalog.json` 裡的姿勢；`mobile/test/core/pose_reference_test.dart`
檢查每個檔案都能解析、檔名與 slug 一致、至少 4 個已審核。

```json
{
  "schemaVersion": 1,
  "slug": "wall-arms-up",
  "reviewed": true,
  "reviewedBy": "審核者",
  "reviewedAt": "2026-12-25",
  "source": "photo-estimate",
  "notes": "推估或錄製方式、注意事項",
  "mirrorable": true,
  "angles": [
    { "joint": "leftShoulder", "target": 148, "tolerance": 20 }
  ],
  "spans": [
    { "span": "stance", "target": 0.35, "tolerance": 0.25 }
  ],
  "landmarks": []
}
```

| 欄位 | 說明 |
| --- | --- |
| `reviewed` | 是否經人工審核；`true` 時 `reviewedBy`、`reviewedAt`（YYYY-MM-DD）必填，且至少一個角度目標 |
| `source` | `photo-estimate`（依示範照推估）或 `device-recording`（實機錄製） |
| `mirrorable` | 是否接受左右相反的做法，預設 `true` |
| `angles` | 關節角度目標：`target` 0–180 度、`tolerance` 1–90 度；同一關節不能重複 |
| `spans` | 相對位置目標：`target` 為軀幹長的倍數 |
| `landmarks` | 錄製工具留下的關鍵點中位數（審核對照用，比對時不使用） |

只放與這個姿勢有關的項目：例如「雙手環胸」不需要膝蓋以外的腿部細節時，可以不放髖角。

### 目前的參考姿勢

| slug | 狀態 | 來源 |
| --- | --- | --- |
| `wall-arms-up` | 未審核 | 依示範照推估，**待 owner 實機覆核** |
| `landmark-jump` | 未審核 | 依示範照推估，**待 owner 實機覆核** |
| `landmark-arms-cross` | 未審核 | 依示範照推估，**待 owner 實機覆核**（手腕被手臂遮住時信心可能偏低） |
| `mountain-point-far` | 未審核 | 依示範照推估，**待 owner 實機覆核** |
| `garden-bench-relax` | 未審核（範例） | 依示範照推估；坐姿 2D 角度易失真，需實機錄製 |

目前沒有已審核姿勢，覆核流程見下方「審核流程（實機錄製工具）」。上面四個姿勢的角度是
Claude Code 在 2026-12-25 依 AI 合成示範照（根目錄 `assets/poses/<slug>.png`）目測關節位置
推估，PRODUCT_SPEC 要求人工審核後才出提示，因此 owner 實機覆核前維持 `reviewed: false`。
覆核通過後，填入實際審核者 `reviewedBy`、審核日期 `reviewedAt`，再改成 `reviewed: true`。

## 審核流程（實機錄製工具）

1. 以 debug 或 profile 版（`fvm flutter run`）開啟要審核的姿勢 →「用這個姿勢拍」。
2. 示範者照姿勢站好，確認畫面上出現即時骨架。
3. **長按左上的姿勢名牌**：錄製 2 秒的關鍵點（release 版沒有這個功能）。
4. 完成後 JSON 會複製到剪貼簿，也會印在 `flutter run` 的 console
   （`PoseGo reference pose (<slug>):`）。錄到的畫面不足時會提示重錄。
5. 把 JSON 存成 `mobile/assets/poses/references/<slug>.json`。產出一律是
   `reviewed: false`，包含 8 個關節角度與 2 個相對位置（各畫面的中位數）與關鍵點中位數。
6. 審核：刪掉與姿勢無關的項目、調整容差（預設角度 20 度、相對位置 0.3）、
   填 `reviewedBy`／`reviewedAt` 後改成 `reviewed: true`，開 PR。
7. 跑 `fvm flutter test test/core/pose_reference_test.dart` 確認格式。

錄製時關鍵點不會上傳；剪貼簿內容由操作者自行處理，不要貼到公開的地方。
