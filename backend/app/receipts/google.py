"""Google Play 訂閱驗證：呼叫 Android Publisher API `purchases.subscriptionsv2.get`。

https://developers.google.com/android-publisher/api-ref/rest/v3/purchases.subscriptionsv2/get
購買 token 不寫進 log；錯誤只記平台與 HTTP 狀態。
"""

import threading
from collections.abc import Callable
from datetime import UTC, datetime
from typing import Any
from urllib.parse import quote

import httpx

from app.receipts import (
    ReceiptInvalidError,
    StoreStatus,
    StoreUnavailableError,
    VerifiedSubscription,
    logger,
)
from app.settings import Settings

ANDROID_PUBLISHER_SCOPE = "https://www.googleapis.com/auth/androidpublisher"
_API_BASE = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"
_STATE_PREFIX = "SUBSCRIPTION_STATE_"


def _parse_time(value: Any) -> datetime:
    if not isinstance(value, str) or not value:
        raise ReceiptInvalidError("缺少到期時間")
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        raise ReceiptInvalidError("到期時間格式錯誤") from None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=UTC)
    return parsed.astimezone(UTC)


def strip_renewal_suffix(order_id: str) -> str:
    """`GPA.1234-5678-9012-34567..3`（第 3 次續訂）→ `GPA.1234-5678-9012-34567`。"""
    return order_id.split("..", 1)[0]


def map_google_state(state: str, expires_at: datetime, now: datetime) -> StoreStatus:
    name = state.removeprefix(_STATE_PREFIX)
    if name == "ACTIVE":
        return "active"
    if name == "CANCELED":
        # 使用者取消自動續訂，但已付費的期間還沒結束。
        return "active" if expires_at > now else "expired"
    if name == "IN_GRACE_PERIOD":
        return "grace"
    if name in ("ON_HOLD", "PAUSED", "EXPIRED"):
        return "expired"
    raise ReceiptInvalidError(f"訂閱狀態 {name} 不能開通會員")


class GoogleReceiptVerifier:
    def __init__(
        self,
        *,
        package_name: str,
        http: httpx.Client,
        token_provider: Callable[[], str],
        now: Callable[[], datetime] | None = None,
    ) -> None:
        self._package = package_name
        self._http = http
        self._token_provider = token_provider
        self._now = now or (lambda: datetime.now(UTC))

    def verify(self, receipt: str) -> VerifiedSubscription:
        url = (
            f"{_API_BASE}/{quote(self._package, safe='')}"
            f"/purchases/subscriptionsv2/tokens/{quote(receipt, safe='')}"
        )
        try:
            access_token = self._token_provider()
        except Exception as exc:
            logger.error(
                "無法取得 Google Play 服務帳號 token",
                extra={"platform": "google", "error_type": type(exc).__name__},
            )
            raise StoreUnavailableError("無法取得 Google Play 服務帳號 token") from None
        try:
            response = self._http.get(url, headers={"Authorization": f"Bearer {access_token}"})
        except httpx.HTTPError as exc:
            logger.warning(
                "Google Play API 連線失敗",
                extra={"platform": "google", "error_type": type(exc).__name__},
            )
            raise StoreUnavailableError("Google Play API 連線失敗") from None

        status = response.status_code
        if status in (400, 404, 410):
            raise ReceiptInvalidError("Google Play 找不到這筆購買")
        if status in (401, 403):
            # 我方設定的問題（服務帳號權限或 package 名稱），不是使用者的收據有問題。
            logger.error(
                "Google Play API 拒絕服務帳號，請檢查 Play Console 權限",
                extra={"platform": "google", "status": status},
            )
            raise StoreUnavailableError("Google Play API 拒絕服務帳號")
        if not response.is_success:
            logger.warning(
                "Google Play API 回應錯誤", extra={"platform": "google", "status": status}
            )
            raise StoreUnavailableError("Google Play API 暫時無法使用")

        try:
            data = response.json()
        except ValueError:
            raise StoreUnavailableError("Google Play API 回應格式錯誤") from None
        return self._to_verified(data)

    def _to_verified(self, data: dict[str, Any]) -> VerifiedSubscription:
        line_items = data.get("lineItems") or []
        if not line_items or not isinstance(line_items[0], dict):
            raise ReceiptInvalidError("購買沒有訂閱項目")
        item = line_items[0]
        product_id = item.get("productId")
        if not isinstance(product_id, str) or not product_id:
            raise ReceiptInvalidError("購買沒有 productId")
        expires_at = _parse_time(item.get("expiryTime"))
        order_id = data.get("latestOrderId") or item.get("latestSuccessfulOrderId")
        if not isinstance(order_id, str) or not order_id:
            raise ReceiptInvalidError("購買沒有訂單編號")
        state = data.get("subscriptionState")
        if not isinstance(state, str):
            raise ReceiptInvalidError("缺少訂閱狀態")
        return VerifiedSubscription(
            product_id=product_id,
            original_transaction_id=strip_renewal_suffix(order_id),
            status=map_google_state(state, expires_at, self._now()),
            expires_at=expires_at,
            environment="sandbox" if "testPurchase" in data else "production",
        )


def service_account_token_provider(path: str) -> Callable[[], str]:
    """用服務帳號 JSON 取得 androidpublisher 的 access token；第一次呼叫才讀檔，過期自動更新。"""
    lock = threading.Lock()
    holder: dict[str, Any] = {}

    def provide() -> str:
        from google.auth.transport.requests import Request
        from google.oauth2 import service_account

        with lock:
            creds = holder.get("creds")
            if creds is None:
                creds = service_account.Credentials.from_service_account_file(  # type: ignore[no-untyped-call]
                    path, scopes=[ANDROID_PUBLISHER_SCOPE]
                )
                holder["creds"] = creds
            if not creds.valid:
                creds.refresh(Request())
            token: str = creds.token
            return token

    return provide


def build_google_verifier(settings: Settings) -> GoogleReceiptVerifier:
    assert settings.google_play_package_name and settings.google_play_service_account_file
    return GoogleReceiptVerifier(
        package_name=settings.google_play_package_name,
        http=httpx.Client(timeout=settings.iap_http_timeout_seconds),
        token_provider=service_account_token_provider(settings.google_play_service_account_file),
    )


__all__ = [
    "GoogleReceiptVerifier",
    "build_google_verifier",
    "map_google_state",
    "service_account_token_provider",
    "strip_renewal_suffix",
]
