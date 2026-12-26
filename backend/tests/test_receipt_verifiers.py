"""收據驗證器的單元測試：stub、選用規則（資安）、Google、Apple 狀態對應與根憑證指紋。"""

import hashlib
import json
import re
from datetime import UTC, datetime, timedelta
from typing import Any

import httpx
import pytest
import requests
from appstoreserverlibrary.api_client import APIException
from appstoreserverlibrary.models.Environment import Environment
from appstoreserverlibrary.models.JWSRenewalInfoDecodedPayload import JWSRenewalInfoDecodedPayload
from appstoreserverlibrary.models.JWSTransactionDecodedPayload import JWSTransactionDecodedPayload
from appstoreserverlibrary.models.LastTransactionsItem import LastTransactionsItem
from appstoreserverlibrary.models.StatusResponse import StatusResponse
from appstoreserverlibrary.models.SubscriptionGroupIdentifierItem import (
    SubscriptionGroupIdentifierItem,
)
from appstoreserverlibrary.signed_data_verifier import VerificationException, VerificationStatus

from app.receipts import (
    ReceiptInvalidError,
    StoreUnavailableError,
    UnconfiguredReceiptVerifier,
    build_receipt_verifiers,
)
from app.receipts.apple import (
    APPLE_ROOT_CERT_DIR,
    APPLE_ROOT_CERT_FILES,
    AppleReceiptVerifier,
    map_apple_status,
)
from app.receipts.google import GoogleReceiptVerifier, map_google_state, strip_renewal_suffix
from app.receipts.stub import StubReceiptVerifier
from app.settings import Settings, get_settings

NOW = datetime(2027, 1, 1, tzinfo=UTC)


def _settings(**overrides: Any) -> Settings:
    return get_settings().model_copy(update=overrides)


# --- stub ---


def test_stub_parses_active_receipt() -> None:
    result = StubReceiptVerifier(now=lambda: NOW).verify("stub:1000:posego.yearly:7")
    assert result.original_transaction_id == "1000"
    assert result.product_id == "posego.yearly"
    assert result.status == "active"
    assert result.expires_at == NOW + timedelta(days=7)
    assert result.environment == "sandbox"


@pytest.mark.parametrize("days", ["0", "-3"])
def test_stub_non_positive_days_is_expired(days: str) -> None:
    result = StubReceiptVerifier(now=lambda: NOW).verify(f"stub:1:p:{days}")
    assert result.status == "expired"


@pytest.mark.parametrize(
    "receipt",
    ["", "stub", "stub:1:p", "stub:1:p:x", "stub::p:1", "stub:1::1", "real:1:p:1", "stub:1:p:1:2"],
)
def test_stub_rejects_other_formats(receipt: str) -> None:
    with pytest.raises(ReceiptInvalidError):
        StubReceiptVerifier().verify(receipt)


# --- 選用規則（資安）---


def test_local_without_keys_uses_stub() -> None:
    verifiers = build_receipt_verifiers(_settings(app_env="local"))
    assert isinstance(verifiers["apple"], StubReceiptVerifier)
    assert isinstance(verifiers["google"], StubReceiptVerifier)


@pytest.mark.parametrize("env", ["production", "staging", "test", "LOCAL", ""])
def test_non_local_without_keys_never_gets_stub(env: str) -> None:
    verifiers = build_receipt_verifiers(_settings(app_env=env))
    for platform in ("apple", "google"):
        verifier = verifiers[platform]  # type: ignore[index]
        assert not isinstance(verifier, StubReceiptVerifier)
        assert isinstance(verifier, UnconfiguredReceiptVerifier)
        with pytest.raises(StoreUnavailableError):
            verifier.verify("stub:1000:posego.yearly:365")


def test_partial_apple_config_is_not_configured() -> None:
    settings = _settings(app_env="production", apple_iap_issuer_id="i", apple_iap_key_id="k")
    assert settings.apple_iap_configured is False
    assert isinstance(build_receipt_verifiers(settings)["apple"], UnconfiguredReceiptVerifier)


def test_configured_google_uses_real_verifier(tmp_path: Any) -> None:
    settings = _settings(
        app_env="production",
        google_play_package_name="tw.posego.app",
        google_play_service_account_file=str(tmp_path / "sa.json"),
    )
    assert isinstance(build_receipt_verifiers(settings)["google"], GoogleReceiptVerifier)


def test_plan_for_product() -> None:
    settings = _settings(
        iap_yearly_product_ids=" a.yearly , g_yearly ,", iap_monthly_product_ids="a.monthly"
    )
    assert settings.plan_for_product("a.yearly") == "yearly"
    assert settings.plan_for_product("g_yearly") == "yearly"
    assert settings.plan_for_product("a.monthly") == "monthly"
    assert settings.plan_for_product("") is None
    assert settings.plan_for_product("other") is None


# --- Google ---

PACKAGE = "tw.posego.app"


def _google(handler: Any, *, token: Any = None) -> GoogleReceiptVerifier:
    return GoogleReceiptVerifier(
        package_name=PACKAGE,
        http=httpx.Client(transport=httpx.MockTransport(handler)),
        token_provider=token or (lambda: "sa-token"),
        now=lambda: NOW,
    )


def _purchase(state: str, *, expiry: datetime | None = None, **extra: Any) -> dict[str, Any]:
    expiry = expiry or NOW + timedelta(days=30)
    data: dict[str, Any] = {
        "subscriptionState": state,
        "latestOrderId": "GPA.1234-5678-9012-34567..2",
        "lineItems": [
            {"productId": "posego.yearly", "expiryTime": expiry.isoformat().replace("+00:00", "Z")}
        ],
    }
    data.update(extra)
    return data


def _respond(status: int, data: Any = None) -> Any:
    seen: list[httpx.Request] = []

    def handler(request: httpx.Request) -> httpx.Response:
        seen.append(request)
        return httpx.Response(status, content=json.dumps(data or {}).encode())

    handler.seen = seen  # type: ignore[attr-defined]
    return handler


def test_google_active_purchase() -> None:
    handler = _respond(200, _purchase("SUBSCRIPTION_STATE_ACTIVE"))
    result = _google(handler).verify("tok/en+with=chars")
    assert result.status == "active"
    assert result.product_id == "posego.yearly"
    assert result.original_transaction_id == "GPA.1234-5678-9012-34567"  # 去掉 ..2
    assert result.expires_at == NOW + timedelta(days=30)
    assert result.environment == "production"
    request = handler.seen[0]
    assert request.headers["Authorization"] == "Bearer sa-token"
    assert request.url.raw_path.decode().endswith(
        f"/applications/{PACKAGE}/purchases/subscriptionsv2/tokens/tok%2Fen%2Bwith%3Dchars"
    )


def test_google_test_purchase_is_sandbox() -> None:
    data = _purchase("SUBSCRIPTION_STATE_ACTIVE", testPurchase={})
    assert _google(_respond(200, data)).verify("t").environment == "sandbox"


@pytest.mark.parametrize(
    ("state", "days", "expected"),
    [
        ("SUBSCRIPTION_STATE_ACTIVE", 30, "active"),
        ("SUBSCRIPTION_STATE_CANCELED", 3, "active"),
        ("SUBSCRIPTION_STATE_CANCELED", -1, "expired"),
        ("SUBSCRIPTION_STATE_IN_GRACE_PERIOD", 3, "grace"),
        ("SUBSCRIPTION_STATE_ON_HOLD", -1, "expired"),
        ("SUBSCRIPTION_STATE_PAUSED", -1, "expired"),
        ("SUBSCRIPTION_STATE_EXPIRED", -1, "expired"),
    ],
)
def test_google_state_mapping(state: str, days: int, expected: str) -> None:
    data = _purchase(state, expiry=NOW + timedelta(days=days))
    assert _google(_respond(200, data)).verify("t").status == expected


@pytest.mark.parametrize(
    "state",
    [
        "SUBSCRIPTION_STATE_PENDING",
        "SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED",
        "SUBSCRIPTION_STATE_UNSPECIFIED",
    ],
)
def test_google_pending_and_unknown_states_are_invalid(state: str) -> None:
    with pytest.raises(ReceiptInvalidError):
        _google(_respond(200, _purchase(state))).verify("t")


def test_map_google_state_without_prefix() -> None:
    assert map_google_state("ACTIVE", NOW, NOW) == "active"


@pytest.mark.parametrize("status", [400, 404, 410])
def test_google_not_found_is_invalid(status: int) -> None:
    with pytest.raises(ReceiptInvalidError):
        _google(_respond(status)).verify("t")


@pytest.mark.parametrize("status", [401, 403, 429, 500, 503])
def test_google_server_or_credential_errors_are_unavailable(status: int) -> None:
    with pytest.raises(StoreUnavailableError):
        _google(_respond(status)).verify("t")


def test_google_timeout_is_unavailable() -> None:
    def handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ReadTimeout("slow", request=request)

    with pytest.raises(StoreUnavailableError):
        _google(handler).verify("t")


def test_google_token_provider_failure_is_unavailable() -> None:
    def broken() -> str:
        raise FileNotFoundError("sa.json")

    with pytest.raises(StoreUnavailableError):
        _google(_respond(200, _purchase("SUBSCRIPTION_STATE_ACTIVE")), token=broken).verify("t")


def test_google_missing_line_items_is_invalid() -> None:
    data = _purchase("SUBSCRIPTION_STATE_ACTIVE", lineItems=[])
    with pytest.raises(ReceiptInvalidError):
        _google(_respond(200, data)).verify("t")


def test_google_falls_back_to_line_item_order_id() -> None:
    data = _purchase("SUBSCRIPTION_STATE_ACTIVE")
    del data["latestOrderId"]
    data["lineItems"][0]["latestSuccessfulOrderId"] = "GPA.9..0"
    assert _google(_respond(200, data)).verify("t").original_transaction_id == "GPA.9"


@pytest.mark.parametrize(
    ("order", "expected"),
    [("GPA.1-2-3", "GPA.1-2-3"), ("GPA.1-2-3..0", "GPA.1-2-3"), ("GPA.1-2-3..15", "GPA.1-2-3")],
)
def test_strip_renewal_suffix(order: str, expected: str) -> None:
    assert strip_renewal_suffix(order) == expected


def test_google_errors_never_log_token(log_stream: Any) -> None:
    for status in (401, 500):
        with pytest.raises(StoreUnavailableError):
            _google(_respond(status)).verify("SECRET-PURCHASE-TOKEN")
    assert "SECRET-PURCHASE-TOKEN" not in log_stream.getvalue()


# --- Apple ---

MS = 1000
EXP = int((NOW + timedelta(days=30)).timestamp()) * MS
GRACE = int((NOW + timedelta(days=36)).timestamp()) * MS
REVOKED = int((NOW + timedelta(days=2)).timestamp()) * MS


def _dt(ms: int) -> datetime:
    return datetime.fromtimestamp(ms / MS, UTC)


@pytest.mark.parametrize(
    ("status", "revocation", "grace", "expected"),
    [
        (1, None, None, ("active", _dt(EXP))),
        (4, None, GRACE, ("grace", _dt(GRACE))),
        (4, None, None, ("grace", _dt(EXP))),
        (2, None, None, ("expired", _dt(EXP))),
        (3, None, None, ("expired", _dt(EXP))),
        (5, None, None, ("revoked", _dt(EXP))),
        (1, REVOKED, None, ("revoked", _dt(REVOKED))),  # 交易有 revocationDate 就算撤銷
    ],
)
def test_map_apple_status(
    status: int, revocation: int | None, grace: int | None, expected: tuple[str, datetime]
) -> None:
    assert map_apple_status(status, revocation, EXP, grace) == expected


@pytest.mark.parametrize(("status", "expires"), [(None, EXP), (9, EXP), (1, None)])
def test_map_apple_status_rejects_unknown(status: int | None, expires: int | None) -> None:
    with pytest.raises(ReceiptInvalidError):
        map_apple_status(status, None, expires, None)


def test_apple_root_certificate_fingerprints_match_readme() -> None:
    readme = (APPLE_ROOT_CERT_DIR / "README.md").read_text(encoding="utf-8")
    recorded = dict(re.findall(r"\| `([\w.-]+\.cer)` \|.*\| `([0-9a-f]{64})` \|", readme))
    assert set(recorded) == set(APPLE_ROOT_CERT_FILES)
    for name in APPLE_ROOT_CERT_FILES:
        digest = hashlib.sha256((APPLE_ROOT_CERT_DIR / name).read_bytes()).hexdigest()
        assert digest == recorded[name], name


def test_apple_root_certificate_fingerprints_are_known_values() -> None:
    # 與 macOS 系統根憑證庫一致的值（README 記錄來源）；檔案與 README 被一起換掉也擋得住。
    expected = {
        "AppleRootCA-G3.cer": "63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179",
        "AppleRootCA-G2.cer": "c2b9b042dd57830e7d117dac55ac8ae19407d38e41d88f3215bc3a890444a050",
        "AppleIncRootCertificate.cer": (
            "b0b1730ecbc7ff4505142c49f1295e6eda6bcaed7e2c68c5be91b5a11001f024"
        ),
    }
    for name, digest in expected.items():
        assert hashlib.sha256((APPLE_ROOT_CERT_DIR / name).read_bytes()).hexdigest() == digest


class _FakeSignedVerifier:
    """模擬 SignedDataVerifier：依 JWS 字串回傳解碼結果或丟 VerificationException。"""

    def __init__(self, transactions: dict[str, Any], renewals: dict[str, Any] | None = None):
        self.transactions = transactions
        self.renewals = renewals or {}

    def verify_and_decode_transaction(self, jws: str) -> Any:
        result = self.transactions.get(jws, VerificationStatus.VERIFICATION_FAILURE)
        if isinstance(result, VerificationStatus):
            raise VerificationException(result)
        return result

    def verify_and_decode_renewal_info(self, jws: str) -> Any:
        return self.renewals[jws]


class _FakeStatusClient:
    def __init__(self, response: Any = None, error: Exception | None = None) -> None:
        self.response = response
        self.error = error
        self.calls: list[str] = []

    def get_all_subscription_statuses(self, original_tx: str) -> Any:
        self.calls.append(original_tx)
        if self.error is not None:
            raise self.error
        return self.response


def _tx(**overrides: Any) -> JWSTransactionDecodedPayload:
    values: dict[str, Any] = {
        "originalTransactionId": "2000",
        "productId": "posego.yearly",
        "expiresDate": EXP,
    }
    values.update(overrides)
    return JWSTransactionDecodedPayload(**values)


def _status_response(status: int = 1, renewal: str | None = None) -> StatusResponse:
    item = LastTransactionsItem(
        originalTransactionId="2000",
        rawStatus=status,
        signedTransactionInfo="latest-jws",
        signedRenewalInfo=renewal,
    )
    return StatusResponse(
        data=[
            SubscriptionGroupIdentifierItem(
                subscriptionGroupIdentifier="g", lastTransactions=[item]
            )
        ]
    )


def _apple(
    production: dict[str, Any],
    sandbox: dict[str, Any] | None = None,
    *,
    client: _FakeStatusClient,
    allow_sandbox: bool = True,
    renewals: dict[str, Any] | None = None,
) -> tuple[AppleReceiptVerifier, list[Environment]]:
    used: list[Environment] = []

    def factory(env: Environment) -> _FakeStatusClient:
        used.append(env)
        return client

    verifier = AppleReceiptVerifier(
        verifiers={
            Environment.PRODUCTION: _FakeSignedVerifier(production, renewals),  # type: ignore[dict-item]
            Environment.SANDBOX: _FakeSignedVerifier(sandbox or {}, renewals),  # type: ignore[dict-item]
        },
        status_client=factory,
        allow_sandbox=allow_sandbox,
    )
    return verifier, used


def test_apple_production_transaction_uses_latest_store_status() -> None:
    client = _FakeStatusClient(_status_response(1))
    latest = _tx(productId="posego.monthly", expiresDate=GRACE)
    verifier, used = _apple({"app-jws": _tx(), "latest-jws": latest}, client=client)
    result = verifier.verify("app-jws")
    assert client.calls == ["2000"]
    assert used == [Environment.PRODUCTION]
    assert (result.product_id, result.status, result.environment) == (
        "posego.monthly",  # 以商店最新交易為準
        "active",
        "production",
    )
    assert result.expires_at == _dt(GRACE)


def test_apple_sandbox_fallback_when_allowed() -> None:
    client = _FakeStatusClient(_status_response(1))
    verifier, used = _apple(
        {"app-jws": VerificationStatus.INVALID_ENVIRONMENT},
        {"app-jws": _tx(), "latest-jws": _tx()},
        client=client,
    )
    result = verifier.verify("app-jws")
    assert result.environment == "sandbox"
    assert used == [Environment.SANDBOX]


def test_apple_sandbox_rejected_when_not_allowed() -> None:
    verifier, _ = _apple(
        {"app-jws": VerificationStatus.INVALID_ENVIRONMENT},
        {"app-jws": _tx()},
        client=_FakeStatusClient(_status_response(1)),
        allow_sandbox=False,
    )
    with pytest.raises(ReceiptInvalidError):
        verifier.verify("app-jws")


@pytest.mark.parametrize(
    "status",
    [
        VerificationStatus.VERIFICATION_FAILURE,
        VerificationStatus.INVALID_APP_IDENTIFIER,
        VerificationStatus.INVALID_CHAIN,
    ],
)
def test_apple_bad_signature_is_invalid(status: VerificationStatus) -> None:
    client = _FakeStatusClient(_status_response(1))
    verifier, _ = _apple({"app-jws": status}, client=client)
    with pytest.raises(ReceiptInvalidError):
        verifier.verify("app-jws")
    assert client.calls == []  # 簽章不對就不打商店


def test_apple_retryable_verification_is_unavailable() -> None:
    verifier, _ = _apple(
        {"app-jws": VerificationStatus.RETRYABLE_VERIFICATION_FAILURE},
        client=_FakeStatusClient(_status_response(1)),
    )
    with pytest.raises(StoreUnavailableError):
        verifier.verify("app-jws")


def test_apple_grace_uses_renewal_info() -> None:
    renewal = JWSRenewalInfoDecodedPayload(gracePeriodExpiresDate=GRACE)
    verifier, _ = _apple(
        {"app-jws": _tx(), "latest-jws": _tx()},
        client=_FakeStatusClient(_status_response(4, renewal="renewal-jws")),
        renewals={"renewal-jws": renewal},
    )
    result = verifier.verify("app-jws")
    assert (result.status, result.expires_at) == ("grace", _dt(GRACE))


@pytest.mark.parametrize(
    ("error", "expected"),
    [
        (APIException(404, 4040005), ReceiptInvalidError),
        (APIException(400, 4000008), ReceiptInvalidError),
        (APIException(500), StoreUnavailableError),
        (APIException(401), StoreUnavailableError),
        (requests.Timeout("slow"), StoreUnavailableError),
    ],
)
def test_apple_status_api_errors(error: Exception, expected: type[Exception]) -> None:
    verifier, _ = _apple({"app-jws": _tx()}, client=_FakeStatusClient(error=error))
    with pytest.raises(expected):
        verifier.verify("app-jws")


def test_apple_transaction_missing_from_status_is_invalid() -> None:
    verifier, _ = _apple(
        {"app-jws": _tx(originalTransactionId="other")},
        client=_FakeStatusClient(_status_response(1)),
    )
    with pytest.raises(ReceiptInvalidError):
        verifier.verify("app-jws")
