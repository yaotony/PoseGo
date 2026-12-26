"""在 FastAPI 匯出的 OpenAPI 標上 bearerAuth 與速率限制回應。

授權與速率限制都是 app 層級依賴（app/auth.py、app/rate_limit.py），FastAPI 不會自動把它們
寫進 schema，所以在這裡依每個路由的註記補上：

- 每個端點：429 錯誤封包（帶 `Retry-After`），因為每 IP 限制套用到所有端點。
- 公開端點：`security: []`。
- 其他端點：`security: [{bearerAuth: []}]`，並補上 401、403、503 錯誤封包回應。
- `@sensitive` 端點：503（Redis 不可用時速率限制 fail-closed）。
"""

from typing import Any

from fastapi import FastAPI
from fastapi.openapi.utils import get_openapi
from fastapi.routing import APIRoute, iter_route_contexts

from app.auth import is_public
from app.errors import ErrorEnvelope
from app.rate_limit import is_sensitive

SECURITY_SCHEME_NAME = "bearerAuth"
_ERROR_ENVELOPE_REF = "#/components/schemas/ErrorEnvelope"
_AUTH_RESPONSES = {
    "401": "Authentication required (missing, expired or invalid token)",
    "403": "Authenticated but not allowed (e.g. inactive account)",
    "503": "Identity provider keys are temporarily unavailable",
}
_RATE_LIMITED_DESCRIPTION = "Too many requests; retry after the number of seconds in Retry-After"
_SENSITIVE_UNAVAILABLE_DESCRIPTION = (
    "Rate limit store is unavailable; sensitive operations fail closed"
)


def _error_response(description: str) -> dict[str, Any]:
    return {
        "description": description,
        "content": {"application/json": {"schema": {"$ref": _ERROR_ENVELOPE_REF}}},
    }


def _rate_limited_response() -> dict[str, Any]:
    response = _error_response(_RATE_LIMITED_DESCRIPTION)
    response["headers"] = {
        "Retry-After": {
            "description": "Seconds to wait before retrying",
            "schema": {"type": "integer", "minimum": 1},
        }
    }
    return response


def _ensure_error_envelope_schema(schema: dict[str, Any]) -> None:
    schemas = schema.setdefault("components", {}).setdefault("schemas", {})
    if "ErrorEnvelope" not in schemas:
        envelope = ErrorEnvelope.model_json_schema(ref_template="#/components/schemas/{model}")
        schemas.update(envelope.pop("$defs", {}))
        schemas["ErrorEnvelope"] = envelope


def install_openapi_security(app: FastAPI) -> None:
    def openapi() -> dict[str, Any]:
        if app.openapi_schema:
            return app.openapi_schema
        schema = get_openapi(
            title=app.title,
            version=app.version,
            description=app.description,
            routes=app.routes,
        )
        schema.setdefault("components", {})["securitySchemes"] = {
            SECURITY_SCHEME_NAME: {"type": "http", "scheme": "bearer", "bearerFormat": "JWT"}
        }
        needs_envelope = False
        # iter_route_contexts 會展開 include_router 的子路由（含 prefix）。
        for route in iter_route_contexts(app.routes):
            if not isinstance(route.original_route, APIRoute) or not route.include_in_schema:
                continue
            endpoint = route.endpoint
            for method in route.methods or ():
                path = route.path_format or ""
                operation = schema["paths"].get(path, {}).get(method.lower())
                if operation is None:
                    continue
                responses = operation.setdefault("responses", {})
                responses.setdefault("429", _rate_limited_response())
                needs_envelope = True
                if endpoint is not None and is_sensitive(endpoint):
                    responses.setdefault("503", _error_response(_SENSITIVE_UNAVAILABLE_DESCRIPTION))
                if endpoint is not None and is_public(endpoint):
                    operation["security"] = []
                    continue
                operation["security"] = [{SECURITY_SCHEME_NAME: []}]
                for code, description in _AUTH_RESPONSES.items():
                    responses.setdefault(code, _error_response(description))
        if needs_envelope:
            _ensure_error_envelope_schema(schema)
        app.openapi_schema = schema
        return schema

    app.openapi = openapi  # type: ignore[method-assign]
