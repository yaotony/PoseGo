"""App Store 訂閱驗證：用 Apple 官方的 app-store-server-library（MIT）。

流程：
1. 用 Apple 根憑證（app/data/apple/）驗 App 送來的 StoreKit 2 交易 JWS（x5c 憑證鏈、bundle id）。
   正式環境驗不過且原因是環境不符時，若允許 sandbox 就改用 sandbox 再驗一次。
2. 用 App Store Server API 的 Get All Subscription Statuses 取該訂閱的最新狀態，
   以商店回傳的交易為準（product id、到期日、撤銷），不採信 App 端送來的值。

JWS 不寫進 log；錯誤只記平台、product id 與 original transaction id。
"""

from collections.abc import Callable
from datetime import UTC, datetime
from pathlib import Path
from typing import Any

import requests
from appstoreserverlibrary.api_client import APIError, APIException, AppStoreServerAPIClient
from appstoreserverlibrary.models.Environment import Environment
from appstoreserverlibrary.models.JWSTransactionDecodedPayload import JWSTransactionDecodedPayload
from appstoreserverlibrary.signed_data_verifier import (
    SignedDataVerifier,
    VerificationException,
    VerificationStatus,
)

from app.receipts import (
    ReceiptInvalidError,
    StoreEnvironment,
    StoreStatus,
    StoreUnavailableError,
    VerifiedSubscription,
    logger,
)
from app.settings import Settings

APPLE_ROOT_CERT_DIR = Path(__file__).resolve().parents[1] / "data" / "apple"
APPLE_ROOT_CERT_FILES = (
    "AppleRootCA-G3.cer",
    "AppleRootCA-G2.cer",
    "AppleIncRootCertificate.cer",
)

# Apple 回這些錯誤代表交易不存在或 id 格式錯：是收據的問題，不是商店暫時故障。
_NOT_FOUND_ERRORS = frozenset(
    {
        APIError.ORIGINAL_TRANSACTION_ID_NOT_FOUND,
        APIError.TRANSACTION_ID_NOT_FOUND,
        APIError.INVALID_ORIGINAL_TRANSACTION_ID,
        APIError.INVALID_TRANSACTION_ID,
    }
)

# Get All Subscription Statuses 的 status 值。
_STATUS_ACTIVE = 1
_STATUS_EXPIRED = 2
_STATUS_BILLING_RETRY = 3
_STATUS_GRACE = 4
_STATUS_REVOKED = 5


def load_apple_root_certificates() -> list[bytes]:
    return [(APPLE_ROOT_CERT_DIR / name).read_bytes() for name in APPLE_ROOT_CERT_FILES]


def _from_ms(value: int) -> datetime:
    return datetime.fromtimestamp(value / 1000, UTC)


def map_apple_status(
    status: int | None,
    revocation_ms: int | None,
    expires_ms: int | None,
    grace_expires_ms: int | None,
) -> tuple[StoreStatus, datetime]:
    """Apple 的訂閱狀態與交易日期 → (我們的狀態, 到期日)。"""
    if expires_ms is None:
        raise ReceiptInvalidError("交易沒有到期日，不是自動續訂訂閱")
    if revocation_ms is not None or status == _STATUS_REVOKED:
        return "revoked", _from_ms(revocation_ms if revocation_ms is not None else expires_ms)
    if status == _STATUS_ACTIVE:
        return "active", _from_ms(expires_ms)
    if status == _STATUS_GRACE:
        return "grace", _from_ms(grace_expires_ms if grace_expires_ms is not None else expires_ms)
    if status in (_STATUS_EXPIRED, _STATUS_BILLING_RETRY):
        return "expired", _from_ms(expires_ms)
    raise ReceiptInvalidError(f"不認得的訂閱狀態 {status}")


class _TimeoutAppStoreClient(AppStoreServerAPIClient):
    """官方 client 的同步版把逾時寫死成 30 秒；這裡改用設定的 IAP_HTTP_TIMEOUT_SECONDS。"""

    def __init__(self, *args: Any, timeout: float, **kwargs: Any) -> None:
        super().__init__(*args, **kwargs)
        self._timeout = timeout

    def _execute_request(
        self,
        method: str,
        url: str,
        params: dict[str, str | list[str]],
        headers: dict[str, str],
        json: dict[str, Any] | None,
        data: bytes | None,
    ) -> requests.Response:
        return requests.request(
            method,
            url,
            params=params,
            headers=headers,
            json=json,
            data=data,
            timeout=self._timeout,
        )


StatusClientFactory = Callable[[Environment], Any]


class AppleReceiptVerifier:
    def __init__(
        self,
        *,
        verifiers: dict[Environment, SignedDataVerifier],
        status_client: StatusClientFactory,
        allow_sandbox: bool,
    ) -> None:
        self._verifiers = verifiers
        self._status_client = status_client
        self._allow_sandbox = allow_sandbox

    def _decode_transaction(self, jws: str) -> tuple[JWSTransactionDecodedPayload, Environment]:
        try:
            return (
                self._verifiers[Environment.PRODUCTION].verify_and_decode_transaction(jws),
                Environment.PRODUCTION,
            )
        except VerificationException as exc:
            if exc.status == VerificationStatus.INVALID_ENVIRONMENT and self._allow_sandbox:
                return self._decode_in(Environment.SANDBOX, jws), Environment.SANDBOX
            raise self._verification_error(exc) from None

    def _decode_in(self, env: Environment, jws: str) -> JWSTransactionDecodedPayload:
        try:
            return self._verifiers[env].verify_and_decode_transaction(jws)
        except VerificationException as exc:
            raise self._verification_error(exc) from None

    @staticmethod
    def _verification_error(exc: VerificationException) -> Exception:
        if exc.status == VerificationStatus.RETRYABLE_VERIFICATION_FAILURE:
            # 憑證線上檢查（OCSP）暫時失敗。
            return StoreUnavailableError("暫時無法驗證 Apple 憑證")
        return ReceiptInvalidError(f"Apple 簽章驗證失敗（{exc.status.name}）")

    def verify(self, receipt: str) -> VerifiedSubscription:
        payload, env = self._decode_transaction(receipt)
        original_tx = payload.originalTransactionId
        if not original_tx:
            raise ReceiptInvalidError("交易沒有 originalTransactionId")
        log_extra = {"platform": "apple", "original_transaction_id": original_tx}

        try:
            response = self._status_client(env).get_all_subscription_statuses(original_tx)
        except APIException as exc:
            if exc.http_status_code == 404 or exc.api_error in _NOT_FOUND_ERRORS:
                raise ReceiptInvalidError("App Store 找不到這筆交易") from None
            logger.warning(
                "App Store Server API 回應錯誤",
                extra={**log_extra, "status": exc.http_status_code},
            )
            raise StoreUnavailableError("App Store Server API 暫時無法使用") from None
        except requests.RequestException as exc:
            logger.warning(
                "App Store Server API 連線失敗",
                extra={**log_extra, "error_type": type(exc).__name__},
            )
            raise StoreUnavailableError("App Store Server API 連線失敗") from None

        item = next(
            (
                tx
                for group in response.data or []
                for tx in group.lastTransactions or []
                if tx.originalTransactionId == original_tx
            ),
            None,
        )
        if item is None or not item.signedTransactionInfo:
            raise ReceiptInvalidError("App Store 沒有這筆訂閱的狀態")

        transaction = self._decode_in(env, item.signedTransactionInfo)
        grace_ms: int | None = None
        if item.signedRenewalInfo:
            try:
                renewal = self._verifiers[env].verify_and_decode_renewal_info(
                    item.signedRenewalInfo
                )
            except VerificationException as exc:
                raise self._verification_error(exc) from None
            grace_ms = renewal.gracePeriodExpiresDate
        status, expires_at = map_apple_status(
            item.rawStatus, transaction.revocationDate, transaction.expiresDate, grace_ms
        )
        if not transaction.productId:
            raise ReceiptInvalidError("交易沒有 productId")
        environment: StoreEnvironment = "sandbox" if env == Environment.SANDBOX else "production"
        return VerifiedSubscription(
            product_id=transaction.productId,
            original_transaction_id=original_tx,
            status=status,
            expires_at=expires_at,
            environment=environment,
        )


def build_apple_verifier(settings: Settings) -> AppleReceiptVerifier:
    assert settings.apple_iap_private_key is not None
    assert settings.apple_bundle_id and settings.apple_iap_key_id and settings.apple_iap_issuer_id
    roots = load_apple_root_certificates()
    bundle_id = settings.apple_bundle_id
    verifiers = {
        Environment.PRODUCTION: SignedDataVerifier(
            roots, True, Environment.PRODUCTION, bundle_id, settings.apple_app_apple_id
        ),
        Environment.SANDBOX: SignedDataVerifier(roots, True, Environment.SANDBOX, bundle_id),
    }
    signing_key = settings.apple_iap_private_key.get_secret_value().replace("\\n", "\n").encode()
    key_id = settings.apple_iap_key_id
    issuer_id = settings.apple_iap_issuer_id
    timeout = settings.iap_http_timeout_seconds
    clients: dict[Environment, AppStoreServerAPIClient] = {}

    def status_client(env: Environment) -> AppStoreServerAPIClient:
        if env not in clients:
            clients[env] = _TimeoutAppStoreClient(
                signing_key, key_id, issuer_id, bundle_id, env, timeout=timeout
            )
        return clients[env]

    return AppleReceiptVerifier(
        verifiers=verifiers,
        status_client=status_client,
        allow_sandbox=settings.apple_iap_allow_sandbox,
    )
