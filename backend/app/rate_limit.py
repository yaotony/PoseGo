"""以 Redis 計數的速率限制：每 IP 與每使用者，超限回 429 並帶 Retry-After。

- 掛在 app 層級（`create_app` 的 `dependencies`），順序是：
  `limit_by_ip` → `require_authentication` → `limit_by_user`。
  先限 IP，連 token 錯誤的請求（暴力嘗試）也會被計數；通過身分驗證後再限每個使用者。
- 演算法：固定時間窗計數（key 帶時間窗編號，INCR＋EXPIRE）。時間窗交界最多可能放行兩倍額度，
  以目前「防濫用」的目的可以接受。
- Redis key 不放原始 IP 或 token `sub`，只放 SHA-256 雜湊前 32 字元，且隨時間窗過期。
- Redis 不可用：
  - 一般端點 fail-open：放行並記 warning log（不記 IP、sub）。
  - 以 `@sensitive` 標記的端點 fail-closed：回 503 `rate_limit_unavailable`。
  失敗後 `redis_retry_seconds` 內不再連 Redis（避免每個請求都等連線逾時）。
- 限制值由環境變數設定（`RATE_LIMIT_*`，見 app/settings.py 與 .env.example）。

敏感端點（未來的同意紀錄、刪除帳號、上傳意圖、雲端 AI 分析）一律加 `@sensitive`：

    @router.post("/consents")
    @sensitive
    def create_consent(...): ...
"""

import hashlib
import logging
import threading
import time
from collections.abc import Callable
from dataclasses import dataclass
from functools import lru_cache
from typing import Annotated, Any, Protocol

import redis
from fastapi import Depends, Request

from app.auth import TokenClaims
from app.errors import RateLimitExceededError, ServiceUnavailableError
from app.logging_config import APP_LOGGER
from app.settings import get_settings

logger = logging.getLogger(APP_LOGGER)

_SENSITIVE_ENDPOINTS: set[Callable[..., Any]] = set()
_KEY_PREFIX = "posego:rl"
_MSG_LIMITED = "請求太頻繁，請稍後再試。"
_MSG_UNAVAILABLE = "暫時無法處理這項請求，請稍後再試。"


def sensitive[EndpointT: Callable[..., Any]](endpoint: EndpointT) -> EndpointT:
    """標記敏感端點：Redis 不可用時速率限制 fail-closed（回 503）。`@router.*` 上下順序都可以。"""
    _SENSITIVE_ENDPOINTS.add(endpoint)
    return endpoint


def is_sensitive(endpoint: Callable[..., Any]) -> bool:
    return endpoint in _SENSITIVE_ENDPOINTS


class CounterStore(Protocol):
    """速率限制需要的 Redis 子集合（測試可換成 fakeredis 或故障的假物件）。"""

    def pipeline(self, transaction: bool = True) -> Any: ...


@dataclass(frozen=True)
class Decision:
    allowed: bool
    retry_after: int


class RateLimiter:
    def __init__(
        self,
        store: CounterStore,
        *,
        enabled: bool,
        window_seconds: int,
        ip_limit: int,
        user_limit: int,
        redis_retry_seconds: float = 5.0,
        clock: Callable[[], float] = time.time,
    ) -> None:
        self.store = store
        self.enabled = enabled
        self.window_seconds = window_seconds
        self.ip_limit = ip_limit
        self.user_limit = user_limit
        self.redis_retry_seconds = redis_retry_seconds
        self.clock = clock
        self._down_until = 0.0
        self._lock = threading.Lock()

    def hit(self, scope: str, identity: str, limit: int) -> Decision:
        """把這次請求計入 (scope, identity) 目前的時間窗。Redis 失敗時丟出 redis.RedisError。"""
        now = self.clock()
        if now < self._down_until:
            raise redis.ConnectionError("rate limit store marked unavailable")
        window = int(now // self.window_seconds)
        digest = hashlib.sha256(identity.encode()).hexdigest()[:32]
        key = f"{_KEY_PREFIX}:{scope}:{digest}:{window}"
        try:
            pipe = self.store.pipeline(transaction=True)
            pipe.incr(key)
            pipe.expire(key, self.window_seconds + 1)
            count = int(pipe.execute()[0])
        except (redis.RedisError, OSError):
            with self._lock:
                self._down_until = self.clock() + self.redis_retry_seconds
            raise
        if count <= limit:
            return Decision(allowed=True, retry_after=0)
        retry_after = max(1, (window + 1) * self.window_seconds - int(now))
        return Decision(allowed=False, retry_after=retry_after)


@lru_cache
def get_rate_limiter() -> RateLimiter:
    """FastAPI 依賴；連線池跟著這個單例。測試以 dependency_overrides 換成 fakeredis。"""
    settings = get_settings()
    client = redis.Redis.from_url(
        settings.redis_url,
        socket_connect_timeout=settings.dependency_timeout_seconds,
        socket_timeout=settings.dependency_timeout_seconds,
    )
    return RateLimiter(
        client,
        enabled=settings.rate_limit_enabled,
        window_seconds=settings.rate_limit_window_seconds,
        ip_limit=settings.rate_limit_ip_requests,
        user_limit=settings.rate_limit_user_requests,
        redis_retry_seconds=settings.rate_limit_redis_retry_seconds,
    )


Limiter = Annotated[RateLimiter, Depends(get_rate_limiter)]


def _endpoint_is_sensitive(request: Request) -> bool:
    endpoint = getattr(request.scope.get("route"), "endpoint", None)
    return endpoint is not None and is_sensitive(endpoint)


def _enforce(request: Request, limiter: RateLimiter, scope: str, identity: str, limit: int) -> None:
    try:
        decision = limiter.hit(scope, identity, limit)
    except (redis.RedisError, OSError) as exc:
        if _endpoint_is_sensitive(request):
            raise ServiceUnavailableError("rate_limit_unavailable", _MSG_UNAVAILABLE) from None
        # fail-open：只記類型，不記 IP、sub 或連線字串。
        logger.warning(
            "rate limit store unavailable; request allowed",
            extra={"error_type": type(exc).__name__},
        )
        return
    if not decision.allowed:
        raise RateLimitExceededError(_MSG_LIMITED, retry_after=decision.retry_after)


def limit_by_ip(request: Request, limiter: Limiter) -> None:
    """app 層級依賴：每個來源 IP 的請求數上限（含公開端點與身分驗證失敗的請求）。"""
    if not limiter.enabled:
        return
    # request.client 由 uvicorn 決定；只在 FORWARDED_ALLOW_IPS 信任的代理後才採用 X-Forwarded-For。
    client_ip = request.client.host if request.client else "unknown"
    _enforce(request, limiter, "ip", client_ip, limiter.ip_limit)


def limit_by_user(request: Request, limiter: Limiter) -> None:
    """app 層級依賴（排在 require_authentication 之後）：每個登入使用者的請求數上限。

    使用者以 (正規 issuer, sub) 識別（與 users 的 auth_issuer＋auth_subject 一對一），
    不必為了計數查資料庫。用正規 issuer 而不是 token 原始的 `iss`：Google 的兩種 iss 寫法
    是同一個使用者，要共用同一個額度。
    公開端點沒有驗 token，只受每 IP 限制。
    """
    if not limiter.enabled:
        return
    claims = getattr(request.state, "auth_claims", None)
    if not isinstance(claims, TokenClaims):
        return
    key = f"{claims.issuer}\x00{claims.subject}"
    _enforce(request, limiter, "user", key, limiter.user_limit)
