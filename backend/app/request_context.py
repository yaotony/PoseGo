"""以 contextvar 保存目前請求的 request ID，讓 log 與錯誤封包都能讀到。"""

from contextvars import ContextVar

request_id_var: ContextVar[str | None] = ContextVar("request_id", default=None)


def get_request_id() -> str | None:
    return request_id_var.get()
