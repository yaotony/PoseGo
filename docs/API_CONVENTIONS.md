# API Conventions

- Base path: `/api/v1`.
- JSON request/response; UTF-8.
- UUID identifiers.
- Timestamps are ISO-8601 UTC.
- Pagination: list endpoints use `limit` (default 20, max 100) and `offset` (default 0) and return `{items, total, limit, offset}`; `total` counts the items matching the filters. Ordering is deterministic (e.g. `/poses` by `slug`). Cursor-based paging is only for future feed-like endpoints.
- Errors use a consistent envelope: `{"error":{"code":"...","message":"...","request_id":"..."}}`.
- Authentication: OIDC/JWT bearer token（`Authorization: Bearer <jwt>`）。預設拒絕：除 `/health`、`/ready`、`/api/v1/meta` 與姿勢圖鑑 `/api/v1/poses`、`/api/v1/poses/{poseId}`（公開內容，不含使用者資料）外，所有端點都要有效 token；公開端點要在程式以 `@public`（`backend/app/auth.py`）標記，並在 OpenAPI 寫 `security: []`。
- 401：沒有 token（`unauthorized`）、過期（`token_expired`）、簽章錯誤或 iss／aud 不符（`invalid_token`），回應帶 `WWW-Authenticate`。403：身分已確認但不允許（例如帳號停用，`account_inactive`）。503：無法取得提供者的 JWKS（`auth_unavailable`）。
- 使用者資源（收藏、拍攝 session、同意紀錄等）一律以目前使用者過濾（`get_current_user` 搭配 `scope_to_user`／`get_owned_or_404`）；他人的資源與不存在的資源同樣回 404。
- 姿勢圖鑑：`/poses` 的篩選（`people_count`、`gender`、`scene`、`style`、`difficulty`）以 AND 組合；`scene`／`style` 是 slug，未知 slug 回空清單而不是錯誤；`difficulty` 的值是 `beginner`／`intermediate`／`advanced`（App 本機 catalog 的 `mid` 對應 `intermediate`）。回應的 `scene` 是相關度最高的場景。`thumbnail_url` 在取得授權素材前是 `placeholder://` 佔位，App 依 `slug` 取內建示範照。
- Media uploads: production should use a create-upload-intent endpoint and direct signed upload, not proxy large media through the API.
- Never return internal provider prompts, secrets, or raw exception traces.
- Operations 端點 `/health`、`/ready` 在伺服器根目錄，不在 `/api/v1` 之下。合約的處理方式見 `openapi/README.md`。
