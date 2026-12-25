# 在 repo 根目錄執行。後端品質檢查見 README「Local development」。
REDOCLY := npx --yes @redocly/cli@2.99.0

.PHONY: openapi-lint openapi-check openapi

openapi-lint: ## 以 Redocly 檢查 openapi/openapi.yaml（設定檔：redocly.yaml）
	$(REDOCLY) lint openapi/openapi.yaml

openapi-check: ## 比對合約中 x-status: implemented 的路徑與 FastAPI 匯出的 schema
	uv run --project backend python backend/scripts/check_openapi.py

openapi: openapi-lint openapi-check
