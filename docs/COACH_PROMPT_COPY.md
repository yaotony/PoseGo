# 即時教練提示文案規範與清單

拍攝畫面左下的提示區（DESIGN.md「Coach Prompt」）同時只顯示一條提示，告訴使用者
「現在這一步」要怎麼動。本頁是文案的唯一依據；新增或修改提示時先改這裡，再改
`mobile/lib/l10n/app_zh.arb`（範本語系）與 `app_en.arb`。

## 規範

依 docs/PRODUCT_SPEC.md 的 Acceptance principles：AI 輸出是**引導**，不是對外貌的評斷。

1. **只描述動作**：說哪個部位、往哪個方向、動多少。例如「左手臂再抬高一點」。
2. **一次一個動作**：一條提示只講一個部位、一個方向，不用逗號串兩件事。
3. **語氣是「再……一點」**：小幅、可做到的調整，不用命令句、不加驚嘆號。
4. **左右以使用者自己的身體為準**（不是畫面的左右）。比對時接受左右相反的做法，
   提示指的是使用者實際在用的那一側。
5. **不評斷外貌或身材**：不提臉、皮膚、胖瘦、比例、年紀，不說好看／不好看。
6. **不打分、不說對錯**：沒有分數、百分比、星等，不說「錯了」「不對」「失敗」。
   達成時只說「姿勢到位」。
7. **看不清楚時說明怎麼讓 AI 看到**（「讓全身都進到畫面裡」），不暗示使用者做錯。
8. **英文版同樣只描述動作**，用 “a little” 表示小幅調整。

### 禁用字詞

`mobile/test/coach_copy_test.dart` 會檢查每一條提示（兩個語系）不含以下字詞，
也檢查每一條提示都有文案、arb 沒有多出來的 `coachCue*`、本頁列出了每一條提示。

- 中文：好看、難看、漂亮、美、醜、帥、可愛、胖、瘦、身材、臉、皮膚、年輕、老、完美、
  分數、得分、滿分、錯、不對、失敗、不好、太差、比例
- 英文：beautiful、pretty、ugly、handsome、cute、attractive、flattering、fat、thin、
  slim、skinny、body shape、figure、face、skin、young、old、perfect、score、point、
  wrong、bad、fail、incorrect、proportion

## 提示清單

觸發條件的角度定義見 docs/COACH_REFERENCE_POSES.md「關節角度」。

| 程式代碼（`CoachCue`） | 觸發條件 | 繁體中文 | English |
| --- | --- | --- | --- |
| `raiseLeftArm` | 左肩角度小於目標 | 左手臂再抬高一點 | Raise your left arm a little |
| `lowerLeftArm` | 左肩角度大於目標 | 左手臂再放低一點 | Lower your left arm a little |
| `raiseRightArm` | 右肩角度小於目標 | 右手臂再抬高一點 | Raise your right arm a little |
| `lowerRightArm` | 右肩角度大於目標 | 右手臂再放低一點 | Lower your right arm a little |
| `straightenLeftElbow` | 左手肘比目標彎 | 左手肘再伸直一點 | Straighten your left elbow a little |
| `bendLeftElbow` | 左手肘比目標直 | 左手肘再彎一點 | Bend your left elbow a little more |
| `straightenRightElbow` | 右手肘比目標彎 | 右手肘再伸直一點 | Straighten your right elbow a little |
| `bendRightElbow` | 右手肘比目標直 | 右手肘再彎一點 | Bend your right elbow a little more |
| `liftLeftLeg` | 左髖角度大於目標（上身與大腿要再折一點） | 左腿再往前抬一點 | Bring your left leg forward a little |
| `lowerLeftLeg` | 左髖角度小於目標（上身與大腿要再打開一點） | 左腿再往下放一點 | Lower your left leg a little |
| `liftRightLeg` | 右髖角度大於目標 | 右腿再往前抬一點 | Bring your right leg forward a little |
| `lowerRightLeg` | 右髖角度小於目標 | 右腿再往下放一點 | Lower your right leg a little |
| `straightenLeftKnee` | 左膝比目標彎 | 左膝再伸直一點 | Straighten your left knee a little |
| `bendLeftKnee` | 左膝比目標直 | 左膝再彎一點 | Bend your left knee a little more |
| `straightenRightKnee` | 右膝比目標彎 | 右膝再伸直一點 | Straighten your right knee a little |
| `bendRightKnee` | 右膝比目標直 | 右膝再彎一點 | Bend your right knee a little more |
| `widenStance` | 雙腳距離小於目標 | 雙腳再打開一點 | Step your feet a little wider |
| `narrowStance` | 雙腳距離大於目標 | 雙腳再收近一點 | Bring your feet a little closer |
| `handsCloser` | 雙手距離大於目標 | 雙手再靠近一點 | Bring your hands a little closer |
| `handsApart` | 雙手距離小於目標 | 雙手再分開一點 | Move your hands a little apart |
| `stepIntoFrame` | 主要關節不在畫面裡或信心太低 | 讓全身都進到畫面裡 | Get your whole body in the frame |
| `poseMatched` | 所有目標都在容差內（已達成，薄荷色貼紙） | 姿勢到位 | You're in position |

即時教練暫停、關閉時，提示區改顯示 #31 的說明（「即時教練暫停」「即時教練已關閉」），
不顯示上表任何提示。

## 自動倒數的說明文案（#38）

自動倒數（控制列開關「穩定後自動倒數」）預設關閉。開啟後姿勢到位連續穩定 2 秒自動倒數；倒數中偏離
超過 0.4 秒即取消。判定參數見 `AutoCountdownTuning`（`stableDuration`、`cancelGrace`、`noticeDuration`），
待實機量測後調整。

| 情境 | 位置 | 中文 | English |
|---|---|---|---|
| 倒數中偏離姿勢而取消 | 提示區，黃色貼紙，停留 4 秒 | 姿勢跑掉了，倒數已取消。回到姿勢穩定後會重新倒數。 | You moved out of the pose, so the countdown was cancelled. It will start again once you hold the pose. |
| 倒數中即時教練失效而取消 | 提示區，黃色貼紙，停留 4 秒 | 即時教練暫停了，倒數已取消。現在可以手動按快門。 | Live coach paused, so the countdown was cancelled. You can still tap the shutter. |
| 開關停用：即時教練被關閉 | 開關下方說明 | 即時教練已關閉，無法自動倒數。要自動倒數請到「我的」開啟，現在可以手動按快門。 | Live coach is off, so auto countdown can't run. Turn it on in Me, or tap the shutter yourself. |
| 開關停用：即時教練暫停 | 開關下方說明 | 即時教練暫停中，無法自動倒數。現在可以手動按快門。 | Live coach is paused, so auto countdown can't run. You can still tap the shutter. |
| 開關停用：姿勢未審核或沒有參考檔 | 開關下方說明 | 這個姿勢還沒有可比對的標準，無法自動倒數。現在可以手動按快門。 | This pose has no reference to compare with, so auto countdown can't run. You can still tap the shutter. |

手動快門與手動倒數永遠可用，不受自動倒數影響。拍完或被取消後，姿勢要先離開「到位」再回來才會再次自動倒數。

## 已知限制（待 owner 審核）

- 「髖」的兩條提示（往前抬／往下放）只看上身與大腿的夾角，分不出是上身前傾還是腿抬起；
  目前四個已審核姿勢都是站姿、容差寬，實際很少觸發。坐姿姿勢上線前要重新檢討文案。
- 「左右」依 MediaPipe 的左右判斷；背對鏡頭的姿勢可能左右對調，背對的姿勢暫不審核。
