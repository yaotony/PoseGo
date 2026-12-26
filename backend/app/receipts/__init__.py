"""商店收據驗證 adapter（#96）。

App 把商店給的收據（Apple：StoreKit 2 交易的 JWS；Google：購買 token）送到
`POST /subscriptions/verify`，由這裡的驗證器向商店確認，回傳統一格式的 `VerifiedSubscription`。

選用規則（`build_receipt_verifiers`）：
- 該平台已設定金鑰 → 正式驗證器（apple.py／google.py）。
- 沒設定且 `APP_ENV == "local"` → `StubReceiptVerifier`（只限本機開發，會記一次 warning）。
- 沒設定且不是 local → `UnconfiguredReceiptVerifier`，一律丟 `StoreUnavailableError`（503）。
  非 local 環境絕對不能拿到 stub，否則任何人都能用假收據開通會員。

收據與購買 token 跟憑證一樣敏感：任何地方都不寫進 log，也不存進資料庫。
"""

import logging
from dataclasses import dataclass
from datetime import datetime
from functools import lru_cache
from typing import Literal, Protocol

from app.logging_config import APP_LOGGER
from app.settings import Settings, get_settings

Platform = Literal["apple", "google"]
StoreStatus = Literal["active", "grace", "expired", "revoked"]
StoreEnvironment = Literal["production", "sandbox"]
PLATFORMS: tuple[Platform, ...] = ("apple", "google")

logger = logging.getLogger(f"{APP_LOGGER}.receipts")


@dataclass(frozen=True, slots=True)
class VerifiedSubscription:
    product_id: str
    original_transaction_id: str
    status: StoreStatus
    expires_at: datetime  # aware UTC
    environment: StoreEnvironment


class ReceiptInvalidError(Exception):
    """收據無效：偽造、簽章錯、bundle／package 不符、找不到交易、交易還在 pending。"""


class StoreUnavailableError(Exception):
    """暫時無法向商店確認：逾時、商店 5xx、我方憑證被拒、非 local 環境卻沒設定。"""


class ReceiptVerifier(Protocol):
    def verify(self, receipt: str) -> VerifiedSubscription: ...


class UnconfiguredReceiptVerifier:
    """非 local 環境沒設定商店金鑰時使用：一律回 503，不接受任何收據。"""

    def __init__(self, platform: Platform) -> None:
        self.platform = platform

    def verify(self, receipt: str) -> VerifiedSubscription:
        raise StoreUnavailableError(f"未設定 {self.platform} 的商店驗證金鑰")


def build_receipt_verifiers(settings: Settings) -> dict[Platform, ReceiptVerifier]:
    from app.receipts.stub import StubReceiptVerifier

    verifiers: dict[Platform, ReceiptVerifier] = {}
    for platform in PLATFORMS:
        if platform == "apple" and settings.apple_iap_configured:
            from app.receipts.apple import build_apple_verifier

            verifiers[platform] = build_apple_verifier(settings)
        elif platform == "google" and settings.google_iap_configured:
            from app.receipts.google import build_google_verifier

            verifiers[platform] = build_google_verifier(settings)
        elif settings.app_env == "local":
            logger.warning(
                "未設定 Apple／Google IAP 金鑰，使用 StubReceiptVerifier，只限本機開發",
                extra={"platform": platform},
            )
            verifiers[platform] = StubReceiptVerifier()
        else:
            verifiers[platform] = UnconfiguredReceiptVerifier(platform)
    return verifiers


@lru_cache
def get_receipt_verifiers() -> dict[Platform, ReceiptVerifier]:
    """FastAPI 依賴；測試用 dependency_overrides 換掉。"""
    return build_receipt_verifiers(get_settings())
