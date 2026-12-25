# OpenAPI 合約

`openapi.yaml` 是 API 的合約（正本）。有兩個檢查，都在 repo 根目錄執行：

| 指令 | 作用 |
| --- | --- |
| `make openapi-lint` | 以 [Redocly CLI](https://redocly.com/docs/cli/) 檢查合約格式與規則（需要 Node／`npx`，設定檔是根目錄的 `redocly.yaml`） |
| `make openapi-check` | 比對合約與 FastAPI 實際匯出的 schema（需要 `uv`） |
| `make openapi` | 兩個都跑 |

不用 make 時的等價指令：

```bash
npx --yes @redocly/cli@2.99.0 lint openapi/openapi.yaml
uv run --project backend python backend/scripts/check_openapi.py
```

比對指令的邏輯也在 `uv run pytest`（`backend/tests/test_openapi_contract.py`）裡執行，所以後端測試同樣會擋下不一致。

## `x-status`

每個 operation 都必須標 `x-status`，缺少會被比對指令報錯：

- `implemented`：程式已實作。比對指令會檢查這個 path + method 在程式中存在、回應狀態碼集合一致、各 2xx 回應 JSON schema 的必填欄位（`required`）一致、授權要求（`security`）一致。程式有、但合約沒有標成 `implemented` 的路徑也會報錯。
- `planned`：尚未實作（目前是 Poses、Recommendations、Favorites、Capture），比對時略過。實作某個路徑時，把它改成 `implemented`，並讓程式與合約一致。

比對失敗會列出每一項差異並以 exit code 1 結束，例如：

```text
GET /api/v1/meta 200：成功回應必填欄位不一致（合約 ['api_version', 'product']，程式 ['api_version', 'extra', 'product']）
```

## 路徑與 servers

`/health`、`/ready` 在伺服器根目錄，不在 `/api/v1` 之下。合約根 `servers` 是 `http://localhost:8000/api/v1`，這兩個 path 另在 path item 層級用 `servers: [{url: http://localhost:8000}]` 覆寫。比對指令會把 path 對應的 server 路徑前綴接上 path 後再與程式的實際路徑比對（例如 `/meta` 比對 `/api/v1/meta`）。

## 授權（`security`）

合約根層級 `security: [{bearerAuth: []}]`：沒寫 `security` 的 operation 預設需要登入，與程式的預設拒絕一致（`backend/app/auth.py`）。公開端點在 operation 寫 `security: []`，程式端則以 `@public` 標記。

程式匯出的 schema 由 `backend/app/openapi_security.py` 依 `@public` 補上 `security`，並替每個需要登入的 operation 加上 401、403、503 錯誤封包回應；所以合約中 implemented 且需要登入的 operation 也要列這三個狀態碼（引用 `Unauthorized`、`Forbidden`、`ServiceUnavailable`）。比對指令會檢查兩邊的授權要求一致，例如：

```text
GET /api/v1/meta：授權要求不一致（合約 公開，程式 bearerAuth）
```

## 速率限制（429、503）

每 IP 速率限制套用到所有端點，所以程式匯出的 schema 會替每個 operation 加上 429（帶 `Retry-After` 標頭）；合約中每個 operation 也要列 429（引用 `TooManyRequests`），否則比對指令會因狀態碼集合不一致而失敗。以 `@sensitive`（`backend/app/rate_limit.py`）標記的端點在 Redis 不可用時回 503，匯出的 schema 會補上 503，合約也要列（引用 `ServiceUnavailable`）。

## 錯誤封包

所有 4xx／5xx 回應都引用 `components/schemas/ErrorEnvelope`（`{"error":{"code","message","request_id"}}`，見 `docs/API_CONVENTIONS.md`），並帶 `X-Request-ID` 回應標頭。程式端對應的是 `backend/app/errors.py` 的 `ErrorEnvelope`；需要在 OpenAPI 出現的錯誤狀態碼，要在 route 以 `responses={503: {"model": ErrorEnvelope}}` 宣告，否則比對指令會因狀態碼集合不一致而失敗。
