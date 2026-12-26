# API Conventions

- Base path: `/api/v1`.
- JSON request/response; UTF-8.
- UUID identifiers.
- Timestamps are ISO-8601 UTC.
- Pagination: `limit` (default 20, max 100) and `cursor` in future cursor-based endpoints.
- Errors use a consistent envelope: `{"error":{"code":"...","message":"...","request_id":"..."}}`.
- Authentication: OIDC/JWT bearer token（`Authorization: Bearer <jwt>`）。預設拒絕：除 `/health`、`/ready`、`/api/v1/meta` 外，所有端點都要有效 token；公開端點要在程式以 `@public`（`backend/app/auth.py`）標記，並在 OpenAPI 寫 `security: []`。
- 401：沒有 token（`unauthorized`）、過期（`token_expired`）、簽章錯誤或 iss／aud 不符（`invalid_token`），回應帶 `WWW-Authenticate`。403：身分已確認但不允許（例如帳號停用，`account_inactive`）。503：無法取得提供者的 JWKS（`auth_unavailable`）。
- 使用者資源（收藏、拍攝 session、同意紀錄等）一律以目前使用者過濾（`get_current_user` 搭配 `scope_to_user`／`get_owned_or_404`）；他人的資源與不存在的資源同樣回 404。
- 速率限制（`backend/app/rate_limit.py`）：每個來源 IP（所有端點，含公開端點與身分驗證失敗的請求）與每個登入使用者各自計數，固定時間窗；限制值由 `RATE_LIMIT_*` 環境變數設定（見 `.env.example`）。超限回 429（`rate_limited`）並帶 `Retry-After`（秒）。OpenAPI 每個 operation 都要列 429（引用 `TooManyRequests`）。
- Redis 不可用時，一般端點放行（fail-open，記 warning log）；敏感端點以 `@sensitive` 標記，改為 fail-closed 回 503（`rate_limit_unavailable`），合約要列 503。同意紀錄、刪除帳號、上傳意圖、雲端 AI 分析等端點實作時一律加 `@sensitive`。
- 來源 IP 取自 uvicorn 的 `request.client`；部署在反向代理後時，要以 uvicorn 的 `--forwarded-allow-ips`（`FORWARDED_ALLOW_IPS`）只信任自家代理，否則 `X-Forwarded-For` 不會被採用（或被偽造）。
- Media uploads: production should use a create-upload-intent endpoint and direct signed upload, not proxy large media through the API.
- Never return internal provider prompts, secrets, or raw exception traces.
- Operations 端點 `/health`、`/ready` 在伺服器根目錄，不在 `/api/v1` 之下。合約的處理方式見 `openapi/README.md`。
