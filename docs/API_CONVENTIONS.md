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
- Media uploads: production should use a create-upload-intent endpoint and direct signed upload, not proxy large media through the API.
- Never return internal provider prompts, secrets, or raw exception traces.
- Operations 端點 `/health`、`/ready` 在伺服器根目錄，不在 `/api/v1` 之下。合約的處理方式見 `openapi/README.md`。
