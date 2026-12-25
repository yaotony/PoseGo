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


def register_exception_handlers(app: FastAPI) -> None:
    app.add_exception_handler(StarletteHTTPException, _http_exception_handler)
    app.add_exception_handler(RequestValidationError, _validation_exception_handler)
    app.add_exception_handler(ServiceUnavailableError, _service_unavailable_handler)
    # 未預期例外由 RequestContextMiddleware 攔截並回 500（見 middleware.py），
    # 這樣 500 回應也能帶 X-Request-ID 並寫入 access log。
