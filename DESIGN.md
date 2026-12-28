---
name: 姿拍 PoseGo
description: 行李箱貼紙：天空藍地面上的白邊模切姿勢貼紙，紅色只留給快門。
colors:
  sky-ground: "#9EDCFF"
  suitcase-ink: "#1F1A2E"
  ink-muted: "#6B6480"
  sticker-white: "#FFFFFF"
  track-mist: "#EEF0F7"
  shutter-red: "#FF4747"
  now-yellow: "#FFD93D"
  done-mint: "#33D6A6"
  grape: "#8A5CFF"
  coral: "#FF7A59"
typography:
  headline:
    fontFamily: "NotoSansTC, PingFang TC, sans-serif"
    fontSize: "30px"
    fontWeight: 900
    lineHeight: 1.15
    letterSpacing: "-0.6px"
  title-coach:
    fontFamily: "NotoSansTC, PingFang TC, sans-serif"
    fontSize: "18px"
    fontWeight: 900
    lineHeight: 1.3
  title-sticker:
    fontFamily: "NotoSansTC, PingFang TC, sans-serif"
    fontSize: "15px"
    fontWeight: 900
    lineHeight: 1.3
  body:
    fontFamily: "NotoSansTC, PingFang TC, sans-serif"
    fontSize: "16px"
    fontWeight: 500
    lineHeight: 1.5
  label:
    fontFamily: "NotoSansTC, PingFang TC, sans-serif"
    fontSize: "13px"
    fontWeight: 700
    lineHeight: 1.3
  label-nav:
    fontFamily: "NotoSansTC, PingFang TC, sans-serif"
    fontSize: "11px"
    fontWeight: 700
    lineHeight: 1.3
  spec:
    fontFamily: "Archivo, NotoSansTC, sans-serif"
    fontSize: "11px"
    fontWeight: 700
    lineHeight: 1.2
    letterSpacing: "0.9px"
    fontVariation: "'wdth' 87.5"
  countdown:
    fontFamily: "Archivo, sans-serif"
    fontSize: "72px"
    fontWeight: 900
    lineHeight: 1
    fontVariation: "'wdth' 87.5"
  segment:
    fontFamily: "Archivo, NotoSansTC, sans-serif"
    fontSize: "14px"
    fontWeight: 800
    lineHeight: 1.2
    fontVariation: "'wdth' 87.5"
rounded:
  photo: "6px"
  chip: "8px"
  sticker-small: "12px"
  sticker: "16px"
  nav-bar: "24px"
  control-bar: "28px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
  xxl: "32px"
  gutter: "16px"
  float-inset: "14px"
components:
  pose-sticker:
    backgroundColor: "{colors.now-yellow}"
    textColor: "{colors.suitcase-ink}"
    typography: "{typography.title-sticker}"
    rounded: "{rounded.sticker}"
    padding: "8px 8px 12px"
  coach-adjust:
    backgroundColor: "{colors.shutter-red}"
    textColor: "{colors.sticker-white}"
    typography: "{typography.title-coach}"
    rounded: "{rounded.sticker-small}"
    padding: "10px 14px"
  coach-done:
    backgroundColor: "{colors.done-mint}"
    textColor: "{colors.suitcase-ink}"
    typography: "{typography.title-coach}"
    rounded: "{rounded.sticker-small}"
    padding: "10px 14px"
  countdown-sticker:
    backgroundColor: "{colors.now-yellow}"
    textColor: "{colors.suitcase-ink}"
    typography: "{typography.countdown}"
    size: "120px"
  filter-chip:
    backgroundColor: "{colors.sticker-white}"
    textColor: "{colors.suitcase-ink}"
    typography: "{typography.label}"
    rounded: "{rounded.chip}"
    height: "40px"
  filter-chip-selected:
    backgroundColor: "{colors.grape}"
    textColor: "{colors.sticker-white}"
  nav-bar:
    backgroundColor: "{colors.sticker-white}"
    textColor: "{colors.ink-muted}"
    typography: "{typography.label-nav}"
    rounded: "{rounded.nav-bar}"
    height: "70px"
  nav-capture:
    backgroundColor: "{colors.shutter-red}"
    textColor: "{colors.sticker-white}"
    size: "66px"
  shutter:
    backgroundColor: "{colors.shutter-red}"
    textColor: "{colors.sticker-white}"
    typography: "{typography.title-coach}"
    size: "82px"
  timer-segment:
    backgroundColor: "{colors.track-mist}"
    textColor: "{colors.suitcase-ink}"
    typography: "{typography.segment}"
    height: "40px"
  timer-segment-selected:
    backgroundColor: "{colors.suitcase-ink}"
    textColor: "{colors.sticker-white}"
  button-primary:
    backgroundColor: "{colors.suitcase-ink}"
    textColor: "{colors.sticker-white}"
    typography: "{typography.label}"
    rounded: "{rounded.sticker}"
    height: "56px"
---

# Design System: 姿拍 PoseGo

## Overview

**Creative North Star: "行李箱貼紙（The Suitcase Sticker Sheet）"**

每個姿勢是一張可以撕下來貼上的旅行貼紙，App 是使用者的行李箱。畫面地面是一整片晴天的天空藍，上面擺著白邊模切、微微翹起、各自歪一點角度的貼紙；每張貼紙只有一個飽和色，文字用深墨紫黑的重字重。這個方向拒絕的是「白底照片格配一個重點色」的相機 App 預設，也拒絕糖果色加卡通圓角的兒童感、霓虹暗黑的電競感。

貼紙是唯一的材質語言：姿勢卡、倒數、修正提示、logo、姿勢名牌都是同一種白邊貼紙，只是大小、填色與角度不同。控制項（分頁列、chip、計時器分段、開關）是標準 Material 元件，以白色材質與墨色重繪，不另創手勢。拍攝畫面讓相機預覽佔滿全螢幕，貼紙浮在預覽上，因為使用者站在兩到四公尺外、常在強光下看螢幕。

所有數值的唯一來源是 `mobile/lib/app/theme/`（`posego_palette.dart`、`posego_tokens.dart`、`posego_typography.dart`、`app_theme.dart`）與 `mobile/lib/shared/widgets/sticker_card.dart`；本文件從那裡導出。

**Key Characteristics:**
- 天空藍地面、白色模切邊、單一飽和填色、向下位移的柔邊陰影。
- 貼紙旋轉 ±2–8°，同一畫面相鄰貼紙方向交錯。
- 中文一律 Noto Sans TC，標題 900；英文規格字用 Archivo 窄體大寫。
- 紅色只出現在快門、拍攝入口與「要調整」提示；黃色只出現在「現在這一步」。

## Colors

一片晴天藍加上五個飽和貼紙色，靠白邊把彩色彼此隔開，所以五色並存也不打架。

### Primary
- **Shutter Red**（#FF4747）：主要動作專用：快門、底部分頁列中央的相機鈕、`PoseGo` 字樣；以及修正提示的「要調整」。配白字（3.4:1，只用在 18px 900 以上的大字）。
- **Now Yellow**（#FFD93D）：「現在這一步」：倒數貼紙、作用中的開關軌道；也是姿勢貼紙的填色之一。配墨色字（12.2:1）。

### Secondary
- **Done Mint**（#33D6A6）：已達成的修正提示、場景篩選 chip 的選取態。配墨色字（9.1:1）。
- **Grape**（#8A5CFF）：姿勢貼紙填色；人數（含 1 人・女生／男生）篩選 chip 的選取態。配白字（4.2:1）。
- **Coral**（#FF7A59）：姿勢貼紙填色；難度篩選 chip 的選取態。**配墨色字**（6.6:1）；草稿 B 用白字只有 2.6:1，實作改為墨色。

### Neutral
- **Sky Ground**（#9EDCFF）：所有一般畫面的地面（`scaffoldBackgroundColor`、`ColorScheme.surface`、AppBar）。
- **Suitcase Ink**（#1F1A2E）：全部文字、圖示、一般 FilledButton、計時器選取段、快門外框。也是陰影的基底色。
- **Ink Muted**（#6B6480）：未選取的分頁圖示與標籤、次要說明（白底 5.6:1；天空藍上只有 3.8:1，不要放在地面上當內文）。
- **Sticker White**（#FFFFFF）：模切白邊、浮動分頁列、拍攝控制列、未選取的 chip、圓形圖示鈕。
- **Track Mist**（#EEF0F7）：白色材質上的次要底：計時器軌道、翻轉鏡頭圓鈕、開關關閉時的軌道。

### Named Rules

**The Red Is The Shutter Rule.** 紅色只給主要動作（快門、拍攝入口）與「要調整」的提示。一般按鈕（下一步、允許相機）用墨色 FilledButton；`ColorScheme.primary` 刻意設成墨色而不是紅色。姿勢詳情底部的「用這個姿勢拍」是拍攝入口，用紅色。篩選 chip 不用紅色（#25 起取消草稿 B 的紅色「海邊」chip）。

**The Yellow Is Now Rule.** 黃色只標示「現在這一步」：倒數、作用中的狀態。不要用黃色做裝飾或一般強調。篩選 chip 不用黃色（#25 起取消草稿 B 的黃色「1 人」chip）。

**The Saturated Means Tappable Rule.** 飽和色只出現在可以按的東西上（姿勢貼紙、選取的 chip、快門、相機鈕），以及合約指定的狀態貼紙（倒數、修正提示）。純資訊文字不加彩色底。

## Typography

**Display / Body Font:** Noto Sans TC（內建子集，500／700／900；缺字退回系統字型 PingFang TC）。重字重的黑體讓中文在天空藍與照片上都站得住。
**Label / Spec Font:** Archivo 窄體（wdth 87.5，700／800／900）。只用於大寫英文規格字與數字（`BEGINNER · 1P`、倒數「5」、計時器「3 秒」的數字）；中文字退回 Noto Sans TC。

字型檔放在 `mobile/assets/fonts/`，由 `mobile/tool/fonts/build_fonts.py` 從 Google Fonts 的可變字型切出靜態字重並子集化（Big5 常用字 5401 字＋程式內所有字），兩者皆 SIL OFL 1.1。選內建而不是 google_fonts 執行期下載，是因為戶外常沒網路，首次開啟就要顯示正確字型。

### Hierarchy
- **Headline**（900、30px、行高 1.15、字距 -0.6px）：首頁大標「今天去哪裡？／撕一張姿勢貼紙」，兩行。
- **Title / Coach**（900、18px）：修正提示貼紙、快門上的「拍」。18px 900 讓紅底白字達到 AA 大字門檻。
- **Title / Sticker**（900、15px）：姿勢貼紙上的姿勢名、拍攝畫面的姿勢名牌。
- **Body**（500、16px、行高 1.5）：onboarding、權限說明等段落；14px／12px 為 bodyMedium／bodySmall。
- **Label**（700、13px）：篩選 chip；15px 為按鈕文字；11px 為分頁列標籤。
- **Spec**（Archivo 700、11px、字距 0.9px、大寫）：姿勢卡規格「BEGINNER · 1P」。
- **Countdown**（Archivo 900、72px；兩位數時 60px）：倒數貼紙的數字，要在 2–4 公尺外看得到。
- **Segment**（Archivo 800、14px）：計時器分段「3 秒／5 秒／10 秒」。

## Layout

手機單欄。畫面左右邊界統一 16px（`gutter`）；浮動分頁列與拍攝控制列離螢幕左右 14px（`float-inset`），離底部 `max(底部安全區 - 16, 14)`，在有 home indicator 的 iPhone 上約 18px（與草稿 B 一致）。間距以 4 為基數：4／8／12／16／24／32。

- **首頁**：logo 與搜尋鈕一列 → 24px → 兩行大標 → 8px → 人數列、場景列（各一列可橫向捲動的 chip，間距 8）→ 12px → 貼紙堆說明（例「海邊 · 女生 20 式」，式數是該組全部）→ 姿勢貼紙堆（所選場景、所選性別的前 4 式；人數不限時女、男各前 2 式）→ 24px → 「看全部 N 式」（OutlinedButton，置中，最小 160×48，右箭頭圖示；清掉難度條件後進圖鑑，沿用同一份場景與性別篩選）→ 合成標示。內容延伸到浮動分頁列後面（`Scaffold.extendBody`），清單底部留出分頁列高度＋24px。
- **姿勢貼紙堆**：兩欄，貼紙寬為螢幕寬 38.5%（120–200px，390 寬時 150px），以四張為一個循環錯落擺放：旋轉 -5°、4°、3°、-4°，右欄往下錯開 22／18px，欄內水平位置各不相同。
- **姿勢圖鑑**：AppBar → 人數、場景、難度三列 chip → 依場景分組（場景名 headlineSmall＋Archivo 式數）的兩欄姿勢貼紙網格，旋轉 -3°、3°、2°、-2° 循環；篩選為空時顯示空狀態與「清除篩選」。每個場景最多 40 式（女 20、男 20），有多個場景時每組先顯示 4 式（人數不限時女、男各 2），組底置中「看全部 N 式」（OutlinedButton、向下箭頭）就地展開，展開後改為「收合」並捲回該組標題；只剩一個場景（例如從首頁「看全部」進來）時直接全部顯示，不出現展開鈕。
- **姿勢詳情**：示範照大貼紙（4:5、旋轉 -2°）→ Archivo 規格字 → 姿勢名（headlineMedium）→ 白色資訊小標籤（場景、人數、難度、構圖）→ 四張白色說明貼紙（身體部位附骨架示意、相機擺位、構圖提示、安全注意）；底部固定紅色「用這個姿勢拍」。
- **拍攝畫面**：預覽全幅；三分格線；骨架導引寬為畫面 54%（上限 260px），頂端在畫面高度 30%；上方為關閉鈕＋姿勢名牌，下一列右側倒數貼紙（右邊距 22px）；下方由下而上是控制列、12px、修正提示（左邊距 16px）。

## Elevation & Depth

貼紙是「微微翹起」而不是「浮在空中」：陰影一律向下位移、柔邊、負擴散，顏色是墨色加透明度。沒有 Material 的 tonal elevation（`surfaceTintColor` 全部透明）。

**Shadow Vocabulary**（`PoseGoShadow`）：
- **lifted**（`0 10px 18px -10px rgba(31,26,46,0.5)`）：姿勢貼紙、倒數貼紙。
- **low**（`0 6px 12px -6px rgba(31,26,46,0.4)`）：logo、姿勢名牌、修正提示、中央相機鈕。
- **floating**（`0 12px 24px -12px rgba(31,26,46,0.5)`）：浮動分頁列、拍攝控制列。
- **chip**（`0 3px 0 rgba(31,26,46,0.15)`，無模糊）：篩選 chip 的厚度，像貼在紙上的厚卡。

**The Peel Not Float Rule.** 新的陰影只能從這四個裡選；不要加大模糊、不要加有色光暈、不要加往上的陰影。

## Shapes

圓角克制：貼紙 16px、小貼紙 12px、chip 8px、貼紙裡的照片 6px；浮動條比較圓（分頁列 24px、控制列 28px）以和貼紙區分。圓形只用在倒數貼紙、快門、相機鈕與圖示鈕。

白色模切邊寬度：一般貼紙 5px（合約）、小貼紙 4px、倒數貼紙 6px、姿勢貼紙 10px（草稿 B 實測約 13px，取 10px 讓大貼紙在天空藍上仍有明確輪廓）。白邊之內的填色區圓角為「外圓角 − 白邊」。

**The Restrained Tilt Rule.** 貼紙旋轉角保持在 ±2–8°（`StickerCard` 超過 ±8° 會 assert）；相鄰貼紙方向交錯。浮動條、chip、按鈕不旋轉；姿勢詳情的長段落說明貼紙與資訊小標籤也不旋轉，旋轉的長段落在強光下難讀。

## Components

### StickerCard（Signature Component）
所有貼紙的唯一實作（`mobile/lib/shared/widgets/sticker_card.dart`）。
- **結構**：白色外框（`stickerEdge`、`borderRadius`、陰影）→ 白邊 padding → 填色區（`Material`，裁切成內圓角）→ padding → 子內容。
- **參數**：`fill`、`foreground`、`angle`（度，正值順時針）、`showEdge`、`edgeWidth`、`borderRadius`、`shape`（`circle` 給倒數）、`padding`、`elevation`（`low`／`lifted`）、`onTap`、`semanticLabel`。`StickerCard.tone(tone:)` 依 `StickerTone` 一起決定填色與前景色。
- **前景色**：子內容的預設文字與圖示色套用 `foreground`；用 `textTheme.xxx` 時要自己 `copyWith(color: foreground)`，因為主題樣式自帶墨色。
- **狀態**：有 `onTap` 時整張是按鈕（InkWell 水波、button semantics）；有 `semanticLabel` 時以它取代子內容的朗讀。

### Pose Sticker（姿勢貼紙）
白邊 10px、單一填色（黃／薄荷／葡萄紫／珊瑚，不用紅；同組任意連續 4 張各不相同，首頁女 2＋男 2 的預覽也各不相同）、示範照（112:132、6px 圓角，缺圖時顯示填色淺一階的佔位：墨色骨架小人＋Archivo 規格字「示範照準備中」；姿勢詳情的大圖佔位另顯示姿勢名，title-large 900）、姿勢名（15px 900）、規格字（Archivo 11px 大寫，例「BEGINNER · 女生」）。點擊進 `/pose/:id`。朗讀「姿勢名，難度，性別，人數，示範照為合成」。

### Coach Prompt（修正提示）
小貼紙（白邊 4px、12px 圓角、low 陰影），18px 900。要調整＝紅底白字、旋轉 -2°；已達成＝薄荷底墨色字加勾號圖示、旋轉 2°。區塊是 live region，提示停留到做到為止。

### Countdown Sticker（倒數貼紙）
120px 黃色圓形貼紙、白邊 6px、旋轉 8°、lifted 陰影，Archivo 900 72px 數字。目前顯示所選計時秒數（靜態示意）。

### Filter Chip（篩選 chip）
標準 `FilterChip`（`StickerFilterChip`），高 40px、8px 圓角、無框線、無勾號、chip 硬邊陰影；每類一列、單選、第一顆是「全部」（不限人數／全部場景／不限難度）。未選取白底，選取依類別填色：人數（含性別）＝葡萄紫、場景＝薄荷、難度＝珊瑚，前景色依 `StickerTone` 規則；不用紅、黃。觸控區不外擴（避免陰影變成方塊）。首頁與圖鑑共用同一份篩選狀態（`PoseFilterScope`）。

### Navigation（浮動分頁列）
標準 `NavigationBar`（高 70px、白底、無選取膠囊），包在 24px 圓角的白色浮動條裡。選取＝墨色實心圖示＋墨色標籤；未選＝`ink-muted` 線框圖示。中央是 66px 紅色凸起相機鈕（4px 白邊、low 陰影，凸出 28px），走完 onboarding 前進教學、之後直接進腳架拍攝。

### Capture Controls（拍攝控制列）
28px 圓角白色浮動條。上排是 `SegmentedButton`（3／5／10 秒，膠囊形、`track-mist` 軌道、選取段墨色白字、不顯示勾號）；下排左為翻轉鏡頭圓鈕（52px、`track-mist`）、中為快門、右為「穩定後自動倒數」`Switch`（開＝黃軌道墨色圓鈕）。

### Shutter（快門）
82px：3px 墨色外框 → 5px 白圈 → 紅色圓面，中央「拍」（18px 900 白字）。手動快門永遠可用。

### Buttons（一般按鈕）
`FilledButton` 墨色底白字、高 56px、16px 圓角；`OutlinedButton` 白底墨色字、無框線。圓形 `IconButton` 白底墨色、最小 48px。

### App Icon（手指取景框＋彩色 PG）
owner 2026-12-28 選定（#111）。兩個白色粗 L 角代表比框手勢；中間是葡萄紫 P 與黃色 G 兩張字母貼紙（白色模切邊＋墨線＋向下柔影），P 左歪 6°、G 右歪 6°，G 的內圈放紅色愛心，再點綴黃、白星星。底色是 icon 專用的粉色漸層（#FF6FB8 → #FF5A7A），這是本系統唯一的粉色，也是「不用天空藍地面」的唯一例外：桌面上要在年輕使用者的圖示堆裡一眼跳出來。App 內畫面不使用這個粉色。黃色在 icon 裡是品牌字母色，不受 The Yellow Is Now Rule 約束。唯一來源是 `design/app-icon/posego_icon.py`，重跑即重產 iOS AppIcon 與 Android legacy／adaptive icon；adaptive 前景縮到 70%，圓形遮罩下不切到取景框。

## Do's and Don'ts

### Do:
- **Do** 從 `context.palette`、`Theme.of(context)` 與 `context.type` 取色取字；畫面裡不寫死顏色或字級。
- **Do** 所有貼紙都用 `StickerCard`；新增貼紙色時先加 `StickerTone`，並確認前景色對比 ≥ 4.5:1（18px 900 以上的大字 ≥ 3:1）。
- **Do** 讓相鄰貼紙旋轉方向交錯，角度保持在 ±2–8°。
- **Do** 合成示範照一律標示為合成（首頁底部的合成標示、朗讀文字）。
- **Do** 控制項沿用標準 Material 元件（NavigationBar、FilterChip、SegmentedButton、Switch、IconButton），只改材質與顏色。

### Don't:
- **Don't** 把紅色（#FF4747）用在快門、拍攝入口、「要調整」以外的地方；一般主要按鈕用墨色。
- **Don't** 把黃色（#FFD93D）當裝飾色；它只代表「現在這一步」。
- **Don't** 在珊瑚（#FF7A59）、黃、薄荷上放白字。
- **Don't** 加超過 16px 的貼紙圓角或超過 ±8° 的旋轉，那會變成兒童貼紙簿。
- **Don't** 用霓虹色、暗色地面或發光陰影；不要加 Material tonal elevation。
