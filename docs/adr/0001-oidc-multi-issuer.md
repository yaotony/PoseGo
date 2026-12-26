# 0001. OIDC 多 issuer 與 (issuer, sub) 使用者識別

- 狀態：已採用
- 日期：2026-12-26
- 相關：issue #64、#95；`backend/app/auth.py`、`backend/app/settings.py`、migration 0005

## 背景

App 要支援 Google 與 Apple 登入（#64）。原本後端只接受一個 OIDC 提供者（`OIDC_ISSUER`、`OIDC_AUDIENCE`、`OIDC_JWKS_URL`），
並以 token 的 `sub` 對應 `users.auth_subject`（唯一）。`sub` 只保證在同一個提供者內唯一，兩個提供者並存後，
只用 `sub` 識別使用者不再安全。

另外，Google 的 ID token 的 `iss` 可能是 `https://accounts.google.com`，也可能是 `accounts.google.com`，兩種都是合法值。

## 決定

1. **設定採「主要提供者＋選用的 Apple」**：保留 `OIDC_ISSUER`、`OIDC_AUDIENCE`、`OIDC_JWKS_URL` 當主要提供者
   （正式環境 Google、本機開發金鑰），新增 `OIDC_APPLE_AUDIENCE`，填 bundle id 才啟用 Apple；Apple 的 issuer 與 JWKS 有預設值。
   程式內部統一轉成 `list[OidcProvider]`，之後要加提供者只改 settings。
2. **issuer 與 audience 都接受逗號分隔清單**，issuer 的第一個值是「正規 issuer」，寫進資料庫時一律存這個值，
   Google 的兩種 `iss` 寫法因此對應同一個使用者。
3. **先依 `iss` 選提供者，再用該提供者的 JWKS 驗簽章**。驗簽前只讀 `iss` 拿來選提供者；`iss` 不在清單就直接回 401，
   不發出任何網路請求。JWKS 網址只來自設定，絕不從 token 推導（防 SSRF）。各提供者 issuer 不可重疊（啟動時檢查）。
4. **JWKS 未知 kid 的強制重抓有冷卻時間**（預設 60 秒），避免以亂編 kid 讓後端不斷去打提供者的 JWKS。
5. **使用者以 `(auth_issuer, auth_subject)` 唯一識別**（migration 0005）。既有資料回填 `https://accounts.google.com`。
6. **後端不存 email 與姓名**，維持既有隱私設計；`users.email` 有唯一限制，同一人用兩個提供者登入時也會撞鍵。
   名稱與 email 只存在 App 本機。
7. **同意紀錄的 `subject_ref` 維持 `HMAC(sub)`，不含 issuer**：`consent_records` 的 trigger 禁止改寫，無法重算舊紀錄；
   Google 的 sub 是純數字、Apple 的是 `000123.xxx.0123` 格式，不會相撞。

## 不採用的做法

- `OIDC_PROVIDERS` 用 JSON 字串：`.env` 與 compose `env_file` 的引號處理容易出錯；只有兩個提供者，固定欄位比較好讀。
- `OIDC_GOOGLE_*` 與 `OIDC_APPLE_*` 兩組對等欄位：要廢掉現有 `OIDC_ISSUER` 系列，本機開發金鑰也沒地方放。
- 後端自己簽發 session token（交換端點）：可解決 Apple token 效期短的問題，但屬於新架構，另開票決定（THREAT_MODEL §9 Q10）。
- 從 token 存 email：見決定 6。
- 重算 `subject_ref`：會被 trigger 擋下，也沒有實際好處。

## 後果

- 同一個人用 Google 與 Apple 登入是兩個帳號（沒有帳號連結）。
- 本機以開發金鑰建立的舊使用者在 0005 後對不上 dev issuer，README 附了修正用的 `UPDATE`。
- 日後若加入 sub 格式可能與既有提供者相撞的提供者，要重新評估 `subject_ref` 的公式。
- 未處理：Apple token 約 10 分鐘效期、刪除帳號時撤銷 Apple 授權、nonce 防重放（THREAT_MODEL §9 Q10～Q12）。
