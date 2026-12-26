"""/subscriptions 的 API 測試：驗證、重複驗證、跨帳號、錯誤碼、會員狀態（需要 PostgreSQL）。

商店驗證器以 dependency_overrides 換成 FakeVerifier，不連任何商店。
"""

from collections.abc import Iterator
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Any

import pytest
from alembic import command
from alembic.config import Config
from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import Engine, create_engine, text
from sqlalchemy.orm import Session, sessionmaker

from app.db.session import get_db_session
from app.receipts import (
    ReceiptInvalidError,
    StoreUnavailableError,
    VerifiedSubscription,
    get_receipt_verifiers,
)
from app.settings import get_settings
from tests.conftest import TokenFactory, bearer

BACKEND_DIR = Path(__file__).resolve().parents[1]
VERIFY = "/api/v1/subscriptions/verify"
ME = "/api/v1/subscriptions/me"
YEARLY = "posego.member.yearly"
MONTHLY = "posego.member.monthly"
SECRET_RECEIPT = "eyJhbGciOiJFUzI1NiJ9.SECRET-RECEIPT-PAYLOAD.signature"


class FakeVerifier:
    """依收據字串回傳預先設定的結果；`error` 有值時丟出該例外。"""

    def __init__(self) -> None:
        self.results: dict[str, VerifiedSubscription] = {}
        self.error: Exception | None = None
        self.calls: list[str] = []

    def verify(self, receipt: str) -> VerifiedSubscription:
        self.calls.append(receipt)
        if self.error is not None:
            raise self.error
        if receipt not in self.results:
            raise ReceiptInvalidError("偽造")
        return self.results[receipt]


def verified(
    *,
    otid: str = "1000000001",
    product: str = YEARLY,
    status: Any = "active",
    days: float = 365,
    env: Any = "production",
) -> VerifiedSubscription:
    return VerifiedSubscription(
        product_id=product,
        original_transaction_id=otid,
        status=status,
        expires_at=(datetime.now(UTC) + timedelta(days=days)).replace(microsecond=0),
        environment=env,
    )


@pytest.fixture
def db_engine(empty_database_url: str) -> Iterator[Engine]:
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.attributes["database_url"] = empty_database_url
    cfg.attributes["skip_logging_config"] = True
    command.upgrade(cfg, "head")
    engine = create_engine(empty_database_url)
    yield engine
    engine.dispose()


@pytest.fixture
def fake() -> FakeVerifier:
    return FakeVerifier()


@pytest.fixture
def api(app: FastAPI, client: TestClient, db_engine: Engine, fake: FakeVerifier) -> TestClient:
    factory = sessionmaker(bind=db_engine, expire_on_commit=False)

    def override() -> Iterator[Session]:
        with factory() as session:
            yield session

    settings = get_settings().model_copy(
        update={"iap_yearly_product_ids": YEARLY, "iap_monthly_product_ids": MONTHLY}
    )
    app.dependency_overrides[get_db_session] = override
    app.dependency_overrides[get_receipt_verifiers] = lambda: {"apple": fake, "google": fake}
    app.dependency_overrides[get_settings] = lambda: settings
    return client


@pytest.fixture
def alice(make_token: TokenFactory) -> dict[str, str]:
    return bearer(make_token("oidc|alice"))


@pytest.fixture
def mallory(make_token: TokenFactory) -> dict[str, str]:
    return bearer(make_token("oidc|mallory"))


def body(receipt: str = SECRET_RECEIPT, product: str = YEARLY, platform: str = "apple") -> Any:
    return {"platform": platform, "product_id": product, "receipt_or_token": receipt}


def rows(engine: Engine) -> list[dict[str, Any]]:
    with engine.connect() as conn:
        return [
            dict(r._mapping)
            for r in conn.execute(text("SELECT * FROM subscriptions ORDER BY created_at"))
        ]


def test_verify_success_records_subscription_without_receipt(
    api: TestClient, db_engine: Engine, fake: FakeVerifier, alice: dict[str, str]
) -> None:
    fake.results[SECRET_RECEIPT] = verified(days=7)
    r = api.post(VERIFY, json=body(), headers=alice)
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["active"] is True
    assert data["plan"] == "yearly"
    assert data["platform"] == "apple"
    assert data["status"] == "active"
    expires = datetime.fromisoformat(data["expires_at"])
    assert expires == fake.results[SECRET_RECEIPT].expires_at

    stored = rows(db_engine)
    assert len(stored) == 1
    row = stored[0]
    assert (row["platform"], row["product_id"], row["plan"], row["environment"]) == (
        "apple",
        YEARLY,
        "yearly",
        "production",
    )
    # 收據原文（或其中任何片段）不能出現在任何欄位。
    for value in row.values():
        assert "SECRET-RECEIPT" not in str(value)
        assert SECRET_RECEIPT not in str(value)


def test_forged_receipt_is_422_receipt_invalid(
    api: TestClient, db_engine: Engine, alice: dict[str, str]
) -> None:
    r = api.post(VERIFY, json=body(receipt="forged"), headers=alice)
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "receipt_invalid"
    assert "WWW-Authenticate" not in r.headers  # 不是 token 問題
    assert rows(db_engine) == []


def test_reverify_same_transaction_updates_single_row(
    api: TestClient, db_engine: Engine, fake: FakeVerifier, alice: dict[str, str]
) -> None:
    fake.results["r1"] = verified(days=7)
    assert api.post(VERIFY, json=body("r1"), headers=alice).status_code == 200
    first = rows(db_engine)[0]

    fake.results["r2"] = verified(days=372)  # 同一筆交易續訂
    r = api.post(VERIFY, json=body("r2"), headers=alice)
    assert r.status_code == 200
    after = rows(db_engine)
    assert len(after) == 1
    assert after[0]["id"] == first["id"]
    assert after[0]["expires_at"] > first["expires_at"]
    assert after[0]["updated_at"] > first["updated_at"]
    assert after[0]["last_verified_at"] > first["last_verified_at"]
    assert after[0]["created_at"] == first["created_at"]


def test_same_transaction_from_other_account_is_409(
    api: TestClient,
    db_engine: Engine,
    fake: FakeVerifier,
    alice: dict[str, str],
    mallory: dict[str, str],
) -> None:
    fake.results["r1"] = verified(days=7)
    assert api.post(VERIFY, json=body("r1"), headers=alice).status_code == 200
    before = rows(db_engine)

    fake.results["r2"] = verified(days=400)
    r = api.post(VERIFY, json=body("r2"), headers=mallory)
    assert r.status_code == 409
    assert r.json()["error"]["code"] == "subscription_owned_by_other_account"
    assert rows(db_engine) == before
    assert api.get(ME, headers=mallory).json()["active"] is False


def test_unknown_product_is_422(api: TestClient, fake: FakeVerifier, alice: dict[str, str]) -> None:
    r = api.post(VERIFY, json=body(product="other.app.yearly"), headers=alice)
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "unknown_product"
    assert fake.calls == []  # 不用打商店


def test_store_product_not_ours_is_receipt_invalid(
    api: TestClient, db_engine: Engine, fake: FakeVerifier, alice: dict[str, str]
) -> None:
    # App 宣稱是年方案，但商店回傳的是別的商品：以商店為準。
    fake.results["r1"] = verified(product="other.app.yearly")
    r = api.post(VERIFY, json=body("r1"), headers=alice)
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "receipt_invalid"
    assert rows(db_engine) == []


def test_store_plan_wins_over_request(
    api: TestClient, fake: FakeVerifier, alice: dict[str, str]
) -> None:
    fake.results["r1"] = verified(product=MONTHLY, days=30)
    r = api.post(VERIFY, json=body("r1", product=YEARLY, platform="google"), headers=alice)
    assert r.status_code == 200
    assert (r.json()["plan"], r.json()["platform"]) == ("monthly", "google")


def test_store_unavailable_is_503(
    api: TestClient, db_engine: Engine, fake: FakeVerifier, alice: dict[str, str]
) -> None:
    fake.error = StoreUnavailableError("逾時")
    r = api.post(VERIFY, json=body(), headers=alice)
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "store_unavailable"
    assert rows(db_engine) == []


def test_verify_success_but_expired_is_200_inactive(
    api: TestClient, fake: FakeVerifier, alice: dict[str, str]
) -> None:
    fake.results["r1"] = verified(status="expired", days=-3)
    r = api.post(VERIFY, json=body("r1"), headers=alice)
    assert r.status_code == 200
    assert r.json()["active"] is False
    assert r.json()["status"] == "expired"


@pytest.mark.parametrize(("method", "path"), [("GET", ME), ("POST", VERIFY)])
def test_requires_authentication(api: TestClient, method: str, path: str) -> None:
    r = api.request(method, path, json=body() if method == "POST" else None)
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "unauthorized"


@pytest.mark.parametrize(
    "bad",
    [
        {"platform": "amazon", "product_id": YEARLY, "receipt_or_token": "x"},
        {"platform": "apple", "product_id": "has space", "receipt_or_token": "x"},
        {"platform": "apple", "product_id": YEARLY, "receipt_or_token": ""},
        {"platform": "apple", "product_id": YEARLY, "receipt_or_token": "x" * 16385},
        {"platform": "apple", "product_id": YEARLY, "receipt_or_token": "x", "user_id": "u"},
    ],
)
def test_verify_rejects_bad_body(api: TestClient, alice: dict[str, str], bad: Any) -> None:
    r = api.post(VERIFY, json=bad, headers=alice)
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "validation_error"


def test_me_without_subscription(api: TestClient, alice: dict[str, str]) -> None:
    r = api.get(ME, headers=alice)
    assert r.status_code == 200
    assert r.json() == {
        "active": False,
        "plan": None,
        "expires_at": None,
        "platform": None,
        "status": None,
    }


@pytest.mark.parametrize(
    ("status", "days", "active"),
    [
        ("active", 30, True),
        ("expired", -1, False),
        ("grace", 5, True),
        ("grace", -1, False),  # 寬限期也過了
        ("revoked", 300, False),
        ("active", -1, False),  # 狀態沒更新，但已過到期日
    ],
)
def test_me_reports_states(
    api: TestClient,
    fake: FakeVerifier,
    alice: dict[str, str],
    status: str,
    days: float,
    active: bool,
) -> None:
    fake.results["r1"] = verified(status=status, days=days)
    assert api.post(VERIFY, json=body("r1"), headers=alice).status_code == 200
    data = api.get(ME, headers=alice).json()
    assert data["active"] is active
    assert data["status"] == status
    assert data["plan"] == "yearly"
    assert data["platform"] == "apple"


def test_me_prefers_active_over_later_inactive(
    api: TestClient, fake: FakeVerifier, alice: dict[str, str]
) -> None:
    fake.results["old"] = verified(otid="1", status="active", days=10)
    fake.results["new"] = verified(otid="2", status="revoked", days=300, product=MONTHLY)
    api.post(VERIFY, json=body("old"), headers=alice)
    api.post(VERIFY, json=body("new"), headers=alice)
    data = api.get(ME, headers=alice).json()
    assert (data["active"], data["status"], data["plan"]) == (True, "active", "yearly")


def test_delete_account_removes_subscriptions(
    api: TestClient, db_engine: Engine, fake: FakeVerifier, alice: dict[str, str]
) -> None:
    fake.results["r1"] = verified()
    assert api.post(VERIFY, json=body("r1"), headers=alice).status_code == 200
    assert len(rows(db_engine)) == 1
    assert api.delete("/api/v1/me", headers=alice).status_code == 204
    assert rows(db_engine) == []


def test_receipt_never_logged(
    api: TestClient, fake: FakeVerifier, alice: dict[str, str], log_stream: Any
) -> None:
    fake.results[SECRET_RECEIPT] = verified()
    api.post(VERIFY, json=body(), headers=alice)
    api.post(VERIFY, json=body(receipt="forged-SECRET-RECEIPT"), headers=alice)
    output = log_stream.getvalue()
    assert "訂閱驗證完成" in output
    assert "SECRET-RECEIPT" not in output
