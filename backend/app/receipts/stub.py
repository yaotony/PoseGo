"""本機開發用的假驗證器：不連商店，收據格式 `stub:<original_transaction_id>:<product_id>:<days>`。

只會在 `APP_ENV == "local"` 且沒設定商店金鑰時被選用（見 app/receipts/__init__.py）。
"""

from collections.abc import Callable
from datetime import UTC, datetime, timedelta

from app.receipts import ReceiptInvalidError, VerifiedSubscription


class StubReceiptVerifier:
    def __init__(self, now: Callable[[], datetime] | None = None) -> None:
        self._now = now or (lambda: datetime.now(UTC))

    def verify(self, receipt: str) -> VerifiedSubscription:
        parts = receipt.split(":")
        if len(parts) != 4 or parts[0] != "stub" or not parts[1] or not parts[2]:
            raise ReceiptInvalidError("不是 stub 收據格式")
        _, original_transaction_id, product_id, days_text = parts
        try:
            days = int(days_text)
        except ValueError:
            raise ReceiptInvalidError("stub 收據的天數不是整數") from None
        now = self._now()
        return VerifiedSubscription(
            product_id=product_id,
            original_transaction_id=original_transaction_id,
            status="active" if days > 0 else "expired",
            expires_at=now + timedelta(days=days),
            environment="sandbox",
        )
