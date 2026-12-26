"""結構化 log：JSON 一行一筆。

只記錄白名單欄位；絕不記錄請求本文、Authorization 標頭、token 或 exception trace。
"""

import json
import logging
import sys
from datetime import UTC, datetime
from typing import Any

from app.request_context import get_request_id

ACCESS_LOGGER = "posego.access"
APP_LOGGER = "posego"

_EXTRA_FIELDS = (
    "method",
    "path",
    "status",
    "duration_ms",
    "error_type",
    # 訂閱驗證（app/receipts/）：只記這三項，絕不記收據或購買 token。
    "platform",
    "product_id",
    "original_transaction_id",
)


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        payload: dict[str, Any] = {
            "timestamp": datetime.fromtimestamp(record.created, UTC).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "message": record.getMessage(),
            "request_id": getattr(record, "request_id", None) or get_request_id(),
        }
        for key in _EXTRA_FIELDS:
            if hasattr(record, key):
                payload[key] = getattr(record, key)
        return json.dumps(payload, ensure_ascii=False)


def configure_logging(level: str = "INFO") -> None:
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter())
    logger = logging.getLogger(APP_LOGGER)
    logger.handlers = [handler]
    logger.setLevel(level.upper())
    logger.propagate = False
