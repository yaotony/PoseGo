"""統一錯誤封包：{"error": {"code", "message", "request_id"}}。"""

from http import HTTPStatus

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.request_context import get_request_id

INTERNAL_ERROR_MESSAGE = "伺服器發生未預期的錯誤，請稍後再試。"


class ErrorBody(BaseModel):
    code: str
    message: str
    request_id: str | None


class ErrorEnvelope(BaseModel):
    """統一錯誤封包的 schema（供 OpenAPI 文件與合約比對使用）。"""

    error: ErrorBody


def error_body(code: str, message: str) -> dict[str, dict[str, str | None]]:
    return {"error": {"code": code, "message": message, "request_id": get_request_id()}}


def error_response(
    status_code: int, code: str, message: str, headers: dict[str, str] | None = None
) -> JSONResponse:
    return JSONResponse(error_body(code, message), status_code=status_code, headers=headers)


def internal_error_response() -> JSONResponse:
    return error_response(500, "internal_error", INTERNAL_ERROR_MESSAGE)


class ServiceUnavailableError(Exception):
    """依賴服務不可用（例如 /ready）。"""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code
        self.message = message


class AuthenticationError(Exception):
    """401：沒有 token，或 token 無效、過期、簽章錯誤、iss／aud 不符。"""

    def __init__(self, code: str, message: str, *, token_presented: bool) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.token_presented = token_presented


class PermissionDeniedError(Exception):
    """403：身分已確認，但不允許存取（例如帳號停用）。"""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code
        self.message = message


class RateLimitExceededError(Exception):
    """429：超過速率限制；`retry_after` 為建議等待秒數（Retry-After 標頭）。"""

    def __init__(self, message: str, *, retry_after: int) -> None:
        super().__init__(message)
        self.code = "rate_limited"
        self.message = message
        self.retry_after = retry_after


class ApiError(Exception):
    """帶自訂錯誤碼的錯誤回應（例如 422 `receipt_invalid`、409、503 `store_unavailable`）。

    `StarletteHTTPException` 的錯誤碼只能是 HTTP 狀態名稱；需要更精確的 `error.code` 時用這個。
    """

    def __init__(self, status_code: int, code: str, message: str) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.code = code
        self.message = message


def _http_code(status_code: int) -> str:
    try:
        return HTTPStatus(status_code).name.lower()
    except ValueError:
        return "http_error"


async def _http_exception_handler(_: Request, exc: Exception) -> JSONResponse:
    assert isinstance(exc, StarletteHTTPException)
    headers = dict(exc.headers) if exc.headers else None
    return error_response(exc.status_code, _http_code(exc.status_code), str(exc.detail), headers)


async def _validation_exception_handler(_: Request, exc: Exception) -> JSONResponse:
    assert isinstance(exc, RequestValidationError)
    fields = sorted({".".join(str(p) for p in e["loc"]) for e in exc.errors()})
    return error_response(422, "validation_error", f"請求內容驗證失敗：{', '.join(fields)}")


async def _service_unavailable_handler(_: Request, exc: Exception) -> JSONResponse:
    assert isinstance(exc, ServiceUnavailableError)
    return error_response(503, exc.code, exc.message)


async def _authentication_handler(_: Request, exc: Exception) -> JSONResponse:
    assert isinstance(exc, AuthenticationError)
    # RFC 6750：有帶 token 但無效時加 error="invalid_token"；不透露是哪一項檢查失敗。
    challenge = 'Bearer error="invalid_token"' if exc.token_presented else "Bearer"
    return error_response(401, exc.code, exc.message, {"WWW-Authenticate": challenge})


async def _permission_denied_handler(_: Request, exc: Exception) -> JSONResponse:
    assert isinstance(exc, PermissionDeniedError)
    return error_response(403, exc.code, exc.message)


async def _rate_limited_handler(_: Request, exc: Exception) -> JSONResponse:
    assert isinstance(exc, RateLimitExceededError)
    return error_response(429, exc.code, exc.message, {"Retry-After": str(exc.retry_after)})


async def _api_error_handler(_: Request, exc: Exception) -> JSONResponse:
    assert isinstance(exc, ApiError)
    return error_response(exc.status_code, exc.code, exc.message)


def register_exception_handlers(app: FastAPI) -> None:
    app.add_exception_handler(StarletteHTTPException, _http_exception_handler)
    app.add_exception_handler(RequestValidationError, _validation_exception_handler)
    app.add_exception_handler(ServiceUnavailableError, _service_unavailable_handler)
    app.add_exception_handler(AuthenticationError, _authentication_handler)
    app.add_exception_handler(PermissionDeniedError, _permission_denied_handler)
    app.add_exception_handler(RateLimitExceededError, _rate_limited_handler)
    app.add_exception_handler(ApiError, _api_error_handler)
    # 未預期例外由 RequestContextMiddleware 攔截並回 500（見 middleware.py），
    # 這樣 500 回應也能帶 X-Request-ID 並寫入 access log。
