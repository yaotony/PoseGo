# API Conventions

- Base path: `/api/v1`.
- JSON request/response; UTF-8.
- UUID identifiers.
- Timestamps are ISO-8601 UTC.
- Pagination: `limit` (default 20, max 100) and `cursor` in future cursor-based endpoints.
- Errors use a consistent envelope: `{"error":{"code":"...","message":"...","request_id":"..."}}`.
- Authentication: OIDC/JWT bearer token; local Phase 0 health endpoints are public.
- Media uploads: production should use a create-upload-intent endpoint and direct signed upload, not proxy large media through the API.
- Never return internal provider prompts, secrets, or raw exception traces.
- Operations 端點 `/health`、`/ready` 在伺服器根目錄，不在 `/api/v1` 之下。合約的處理方式見 `openapi/README.md`。
