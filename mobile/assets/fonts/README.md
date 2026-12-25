# 內建字型

| 檔案 | 字型 | 字重 | 授權 |
| --- | --- | --- | --- |
| `NotoSansTC-{Medium,Bold,Black}-subset.ttf` | Noto Sans TC（子集） | 500／700／900 | SIL OFL 1.1，見 `OFL-NotoSansTC.txt` |
| `ArchivoSemiCondensed-{Bold,ExtraBold,Black}.ttf` | Archivo（wdth 87.5 窄體） | 700／800／900 | SIL OFL 1.1，見 `OFL-Archivo.txt` |

- 來源為 [google/fonts](https://github.com/google/fonts) 的可變字型，由 `mobile/tool/fonts/build_fonts.py` 固定字重並子集化。
- Noto Sans TC 只保留 Big5 常用字（5401 字）、標點與 `lib/` 內出現的每一個字；缺字時 Flutter 會退回系統字型。新增罕用字文案後請重跑腳本。
- 選擇內建字型而不是 google_fonts 執行期下載：App 在戶外常沒有網路，首次開啟就要顯示正確字型，測試也不能依賴網路。
