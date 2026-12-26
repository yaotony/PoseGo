"""速率限制：每 IP、每使用者、429＋Retry-After，以及 Redis 故障時的 fail-open／fail-closed。"""

import io
import json
import os
import socket
from collections.abc import Iterator
from typing import Any

import fakeredis
import pytest
import redis
from fastapi import FastAPI
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.rate_limit import RateLimiter, get_rate_limiter
from app.settings import Settings, get_settings
from tests.conftest import TokenFactory, bearer, make_limiter

T0 = 1_000_000.0  # 剛好是 60 秒時間窗的起點：1_000_000 // 60 = 16666，餘 40 秒


class Clock:
    def __init__(self, now: float = T0) -> None:
        self.now = now

    def __call__(self) -> float:
        return self.now


class BrokenStore:
    """模擬 Redis 不可用：每次呼叫都丟 ConnectionError，並記錄被呼叫幾次。"""

    def __init__(self) -> None:
        self.calls = 0

    def pipeline(self, transaction: bool = True) -> Any:
        self.calls += 1
        raise redis.ConnectionError("Error 111 connecting to cache.invalid:6379")


@pytest.fixture
def clock() -> Clock:
    return Clock()


@pytest.fixture
def use_limiter(client: TestClient, app: FastAPI) -> Iterator[Any]:
    """在 client fixture 之上換掉速率限制器。"""

    def install(limiter: RateLimiter) -> RateLimiter:
        app.dependency_overrides[get_rate_limiter] = lambda: limiter
        return limiter

    yield install


def _assert_429(resp: Any, retry_after: int) -> None:
    assert resp.status_code == 429
    body = resp.json()
    assert set(body) == {"error"}
    assert body["error"]["code"] == "rate_limited"
    assert body["error"]["request_id"] == resp.headers["X-Request-ID"]
    assert resp.headers["Retry-After"] == str(retry_after)


# --- 每 IP 限制 ---


def test_ip_limit_returns_429_with_retry_after(
    client: TestClient, use_limiter: Any, clock: Clock
) -> None:
    use_limiter(make_limiter(ip_limit=3, clock=clock))
    for _ in range(3):
        assert client.get("/api/v1/meta").status_code == 200
    # 目前時間窗結束還有 60 - 40 = 20 秒。
    _assert_429(client.get("/api/v1/meta"), retry_after=20)


def test_ip_limit_resets_in_next_window(client: TestClient, use_limiter: Any, clock: Clock) -> None:
    use_limiter(make_limiter(ip_limit=1, clock=clock))
    assert client.get("/health").status_code == 200
    assert client.get("/health").status_code == 429
    clock.now += 20
    assert client.get("/health").status_code == 200


def test_ip_limit_counts_failed_authentication(
    client: TestClient, use_limiter: Any, make_token: TokenFactory
) -> None:
    # 先限 IP 再驗 token：拿壞 token 暴力嘗試同樣會用完額度。
    use_limiter(make_limiter(ip_limit=3))
    for _ in range(3):
        assert client.get("/_test/whoami", headers=bearer("garbage")).status_code == 401
    resp = client.get("/_test/whoami", headers=bearer(make_token("user-a")))
    assert resp.status_code == 429


def test_ip_limit_is_per_address(client: TestClient, use_limiter: Any, app: FastAPI) -> None:
    use_limiter(make_limiter(ip_limit=1))
    assert client.get("/health").status_code == 200
    assert client.get("/health").status_code == 429
    with TestClient(app, client=("203.0.113.9", 50000)) as other:
        assert other.get("/health").status_code == 200


# --- 每使用者限制 ---


def test_user_limit_is_per_user(
    client: TestClient, use_limiter: Any, clock: Clock, make_token: TokenFactory
) -> None:
    use_limiter(make_limiter(ip_limit=100, user_limit=2, clock=clock))
    token_a = make_token("user-a")
    for _ in range(2):
        assert client.get("/_test/whoami", headers=bearer(token_a)).status_code == 200
    _assert_429(client.get("/_test/whoami", headers=bearer(token_a)), retry_after=20)
    # 同一個 IP 的另一位使用者不受影響。
    assert client.get("/_test/whoami", headers=bearer(make_token("user-b"))).status_code == 200


def test_public_endpoints_only_count_ip(
    client: TestClient, use_limiter: Any, make_token: TokenFactory
) -> None:
    use_limiter(make_limiter(ip_limit=100, user_limit=1))
    token = make_token("user-a")
    for _ in range(3):
        assert client.get("/api/v1/meta", headers=bearer(token)).status_code == 200


def test_redis_keys_hold_no_raw_identifiers(
    client: TestClient, use_limiter: Any, make_token: TokenFactory
) -> None:
    store = fakeredis.FakeRedis()
    use_limiter(make_limiter(store=store))
    client.get("/_test/whoami", headers=bearer(make_token("user-secret-sub")))
    keys = [k.decode() for k in store.keys("*")]
    assert len(keys) == 2
    assert all(k.startswith("posego:rl:") for k in keys)
    assert not any("user-secret-sub" in k or "testclient" in k for k in keys)
    assert all(0 < store.ttl(k) <= 61 for k in keys)


def test_disabled_limiter_never_limits(client: TestClient, use_limiter: Any) -> None:
    store = BrokenStore()
    use_limiter(make_limiter(enabled=False, ip_limit=1, store=store))
    for _ in range(3):
        assert client.get("/health").status_code == 200
    assert store.calls == 0


# --- Redis 不可用 ---


def test_redis_down_general_endpoint_fails_open(
    client: TestClient, use_limiter: Any, make_token: TokenFactory, log_stream: io.StringIO
) -> None:
    use_limiter(make_limiter(store=BrokenStore()))
    assert client.get("/api/v1/meta").status_code == 200
    resp = client.get("/_test/whoami", headers=bearer(make_token("user-a")))
    assert resp.status_code == 200
    records = [json.loads(line) for line in log_stream.getvalue().splitlines()]
    warnings = [r for r in records if r["message"].startswith("rate limit store unavailable")]
    assert warnings and all(r["level"] == "WARNING" for r in warnings)
    assert warnings[0]["error_type"] == "ConnectionError"
    # 不記連線字串、IP 或 sub。
    assert "cache.invalid" not in log_stream.getvalue()
    assert "user-a" not in log_stream.getvalue()


def test_redis_down_sensitive_endpoint_fails_closed(
    client: TestClient, use_limiter: Any, make_token: TokenFactory
) -> None:
    use_limiter(make_limiter(store=BrokenStore()))
    for path, headers in [
        ("/_test/sensitive", bearer(make_token("user-a"))),
        ("/_test/sensitive-public", {}),
    ]:
        resp = client.post(path, headers=headers)
        assert resp.status_code == 503
        body = resp.json()
        assert body["error"]["code"] == "rate_limit_unavailable"
        assert body["error"]["request_id"] == resp.headers["X-Request-ID"]
        assert "cache.invalid" not in resp.text


def test_sensitive_endpoint_works_when_redis_is_up(
    client: TestClient, make_token: TokenFactory
) -> None:
    assert client.post("/_test/sensitive", headers=bearer(make_token("user-a"))).json() == {
        "sub": "user-a"
    }
    assert client.post("/_test/sensitive-public").status_code == 200


def test_sensitive_endpoint_is_still_rate_limited(client: TestClient, use_limiter: Any) -> None:
    use_limiter(make_limiter(ip_limit=1))
    assert client.post("/_test/sensitive-public").status_code == 200
    assert client.post("/_test/sensitive-public").status_code == 429


def test_redis_failure_backs_off(client: TestClient, use_limiter: Any, clock: Clock) -> None:
    store = BrokenStore()
    use_limiter(make_limiter(store=store, clock=clock, redis_retry_seconds=5))
    assert client.get("/health").status_code == 200
    assert client.get("/health").status_code == 200
    # 失敗後 5 秒內不再連 Redis（避免每個請求都等逾時），敏感端點照樣 fail-closed。
    assert store.calls == 1
    assert client.post("/_test/sensitive-public").status_code == 503
    assert store.calls == 1
    clock.now += 6
    assert client.get("/health").status_code == 200
    assert store.calls == 2


def test_unreachable_real_redis_client(
    client: TestClient, use_limiter: Any, make_token: TokenFactory
) -> None:
    """用真的 redis-py 連線到沒有服務的埠：一般端點放行、敏感端點 503。"""
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    store = redis.Redis(host="127.0.0.1", port=port, socket_connect_timeout=0.5)
    use_limiter(make_limiter(store=store, redis_retry_seconds=0))
    assert client.get("/_test/whoami", headers=bearer(make_token("user-a"))).status_code == 200
    assert client.post("/_test/sensitive-public").status_code == 503


# --- 設定 ---


def test_limits_come_from_environment(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("RATE_LIMIT_ENABLED", "false")
    monkeypatch.setenv("RATE_LIMIT_WINDOW_SECONDS", "30")
    monkeypatch.setenv("RATE_LIMIT_IP_REQUESTS", "7")
    monkeypatch.setenv("RATE_LIMIT_USER_REQUESTS", "5")
    monkeypatch.setenv("RATE_LIMIT_REDIS_RETRY_SECONDS", "2.5")
    get_settings.cache_clear()
    get_rate_limiter.cache_clear()
    try:
        limiter = get_rate_limiter()
        assert limiter.enabled is False
        assert limiter.window_seconds == 30
        assert limiter.ip_limit == 7
        assert limiter.user_limit == 5
        assert limiter.redis_retry_seconds == 2.5
    finally:
        get_settings.cache_clear()
        get_rate_limiter.cache_clear()


def test_default_limits() -> None:
    settings = Settings()  # type: ignore[call-arg]
    assert settings.rate_limit_enabled is True
    assert settings.rate_limit_window_seconds == 60
    assert settings.rate_limit_ip_requests == 300
    assert settings.rate_limit_user_requests == 120


@pytest.mark.parametrize(
    ("name", "value"),
    [
        ("RATE_LIMIT_WINDOW_SECONDS", "0"),
        ("RATE_LIMIT_IP_REQUESTS", "-1"),
        ("RATE_LIMIT_USER_REQUESTS", "0"),
        ("RATE_LIMIT_REDIS_RETRY_SECONDS", "301"),
    ],
)
def test_invalid_limits_rejected(monkeypatch: pytest.MonkeyPatch, name: str, value: str) -> None:
    monkeypatch.setenv(name, value)
    with pytest.raises(ValidationError):
        Settings()  # type: ignore[call-arg]


# --- OpenAPI ---


def test_openapi_documents_rate_limit_responses(client: TestClient) -> None:
    schema = client.get("/openapi.json").json()
    for path, item in schema["paths"].items():
        for method, op in item.items():
            assert "429" in op["responses"], f"{method.upper()} {path} 缺少 429"
    health = schema["paths"]["/health"]["get"]["responses"]
    assert "Retry-After" in health["429"]["headers"]
    assert "503" not in health
    assert "503" in schema["paths"]["/_test/sensitive-public"]["post"]["responses"]


# --- 真的 Redis（TEST_REDIS_URL，或以 testcontainers 起 redis:7.4）---


@pytest.fixture(scope="module")
def real_redis() -> Iterator[redis.Redis]:
    explicit = os.environ.get("TEST_REDIS_URL")
    if explicit:
        client = redis.Redis.from_url(explicit)
        yield client
        client.close()
        return
    try:
        from testcontainers.community.redis import RedisContainer

        container = RedisContainer("redis:7.4")
        container.start()
    except Exception as exc:  # 例如 Docker 不可用
        pytest.skip(f"需要 Docker 或 TEST_REDIS_URL 才能跑 Redis 整合測試：{exc}")
    try:
        client = container.get_client()
        yield client
        client.close()
    finally:
        container.stop()


def test_real_redis_counts_and_expires(real_redis: redis.Redis) -> None:
    clock = Clock(T0)
    limiter = RateLimiter(
        real_redis, enabled=True, window_seconds=60, ip_limit=2, user_limit=2, clock=clock
    )
    identity = f"it-{os.urandom(4).hex()}"
    assert limiter.hit("ip", identity, 2).allowed
    assert limiter.hit("ip", identity, 2).allowed
    denied = limiter.hit("ip", identity, 2)
    assert not denied.allowed
    assert denied.retry_after == 20
    keys = real_redis.keys("posego:rl:ip:*:16666")
    assert keys and all(0 < real_redis.ttl(k) <= 61 for k in keys)
    clock.now += 20
    assert limiter.hit("ip", identity, 2).allowed
