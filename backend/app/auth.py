"""OIDC／JWT 身分驗證與預設拒絕授權。

- 預設拒絕：`require_authentication` 掛在 app 層級（`create_app` 的 `dependencies`），
  所有路由都要帶有效的 Bearer token；只有以 `@public` 標記的端點例外
  （目前只有 /health、/ready、/api/v1/meta）。新端點不加註就需要登入。
- 多個 OIDC 提供者（issue #64）：主要提供者（正式環境 Google、本機開發金鑰）加上選用的 Apple。
  `MultiIssuerVerifier` 先讀 token 的 `iss`（未驗簽，只拿來選提供者），不在設定清單就直接回 401、
  不發出任何網路請求；再交給該提供者自己的 `TokenVerifier`，以它自己的 JWKS 驗簽章。
  JWKS 網址只來自設定，絕不從 token 推導（防 SSRF），不同提供者的金鑰不能互通。
- token 驗證：演算法白名單（不接受 HS*／none），並檢查 iss、aud、exp、iat、sub。
  JWKS 由 PyJWKClient 快取；遇到未知 kid 會重抓一次（金鑰輪替），但兩次強制重抓之間有冷卻時間，
  避免攻擊者以亂編的 kid 讓我們不斷去打提供者的 JWKS。
- 使用者：`get_current_user` 以 (正規 issuer, sub) 對應 `users.auth_issuer`＋`users.auth_subject`，
  第一次出現時建立；同一個 sub 在不同 issuer 下是不同使用者。帳號不是 active 回 403。
  不從 token 存 email、姓名等個資（名稱與 email 只存在 App 本機）。
- 使用者資源：一律用 `scope_to_user` / `get_owned_or_404` 以目前使用者過濾，
  他人資源回 404（不透露資源是否存在），防 IDOR。
"""

import json
import threading
import time
import uuid
from collections.abc import Callable, Sequence
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path
from typing import Annotated, Any, Protocol
from urllib.parse import unquote, urlparse

import jwt
from fastapi import Depends, Request
from sqlalchemy import Select, inspect, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.db.models import Base, User
from app.db.session import get_db_session
from app.errors import AuthenticationError, PermissionDeniedError, ServiceUnavailableError
from app.settings import Settings, get_settings

KeyResolver = Callable[[str], Any]
"""依 token（讀 header 的 kid）回傳驗簽用的公鑰。"""

_PUBLIC_ENDPOINTS: set[Callable[..., Any]] = set()
_CLAIMS_STATE_KEY = "auth_claims"
_MAX_SUBJECT_LENGTH = 255  # users.auth_subject VARCHAR(255)

_MSG_MISSING = "需要登入：請在 Authorization 標頭帶 Bearer token。"
_MSG_INVALID = "token 無效，請重新登入。"
_MSG_EXPIRED = "token 已過期，請重新登入。"
_MSG_INACTIVE = "帳號已停用，無法存取。"
_MSG_NOT_FOUND = "找不到指定的資源。"
_MSG_AUTH_UNAVAILABLE = "暫時無法驗證身分，請稍後再試。"


def public[EndpointT: Callable[..., Any]](endpoint: EndpointT) -> EndpointT:
    """標記不需要登入的端點。`@router.get(...)` 上下順序都可以。"""
    _PUBLIC_ENDPOINTS.add(endpoint)
    return endpoint


def is_public(endpoint: Callable[..., Any]) -> bool:
    return endpoint in _PUBLIC_ENDPOINTS


@dataclass(frozen=True)
class TokenClaims:
    subject: str
    claims: dict[str, Any]
    # 正規 issuer（提供者設定的第一個 issuer），不是 token 裡的原始 iss：
    # Google 的 iss 有 "https://accounts.google.com" 與 "accounts.google.com" 兩種寫法，
    # 統一成同一個值才不會把同一個人拆成兩個帳號。
    issuer: str


class SupportsVerify(Protocol):
    def verify(self, token: str) -> TokenClaims: ...


def _as_tuple(value: str | Sequence[str]) -> tuple[str, ...]:
    items = (value,) if isinstance(value, str) else tuple(value)
    if not items:
        raise ValueError("至少要有一個值")
    return items


class TokenVerifier:
    """單一 OIDC 提供者的 token 驗證（一組 issuer、audience 與 JWKS）。"""

    def __init__(
        self,
        *,
        issuer: str | Sequence[str],
        audience: str | Sequence[str],
        algorithms: list[str],
        key_resolver: KeyResolver,
        leeway_seconds: int = 0,
    ) -> None:
        # issuers[0] 是正規 issuer，其餘是同一提供者的別名寫法。
        self.issuers = _as_tuple(issuer)
        self.audiences = _as_tuple(audience)
        self.algorithms = algorithms
        self.key_resolver = key_resolver
        self.leeway_seconds = leeway_seconds

    def verify(self, token: str) -> TokenClaims:
        try:
            header = jwt.get_unverified_header(token)
            # 先擋演算法，避免拿公鑰去驗 HS256 之類的混淆攻擊（decode 也會再檢查一次）。
            if header.get("alg") not in self.algorithms:
                raise jwt.InvalidAlgorithmError("algorithm not allowed")
            key = self.key_resolver(token)
            claims: dict[str, Any] = jwt.decode(
                token,
                key,
                algorithms=self.algorithms,
                audience=list(self.audiences),
                issuer=self.issuers,
                leeway=self.leeway_seconds,
                options={"require": ["exp", "iat", "iss", "aud", "sub"]},
            )
        except jwt.ExpiredSignatureError:
            raise AuthenticationError("token_expired", _MSG_EXPIRED, token_presented=True) from None
        except jwt.PyJWKClientConnectionError:
            # 身分提供者的 JWKS 抓不到：fail closed，但不要讓用戶端誤以為 token 壞了。
            raise ServiceUnavailableError("auth_unavailable", _MSG_AUTH_UNAVAILABLE) from None
        except jwt.PyJWTError:
            # 簽章錯誤、iss／aud 不符、未知 kid、格式錯誤等：統一回同一個訊息。
            raise AuthenticationError("invalid_token", _MSG_INVALID, token_presented=True) from None

        subject = claims.get("sub")
        if not isinstance(subject, str) or not subject or len(subject) > _MAX_SUBJECT_LENGTH:
            raise AuthenticationError("invalid_token", _MSG_INVALID, token_presented=True)
        return TokenClaims(subject=subject, claims=claims, issuer=self.issuers[0])


def _invalid_token() -> AuthenticationError:
    return AuthenticationError("invalid_token", _MSG_INVALID, token_presented=True)


class MultiIssuerVerifier:
    """依 token 的 `iss` 選出對應提供者的 `TokenVerifier` 再驗證。

    驗簽前只讀 `iss` 拿來選提供者，不信任其他內容；`iss` 不在任何提供者的清單就直接回 401，
    不發出任何網路請求。
    """

    def __init__(self, verifiers: Sequence[TokenVerifier]) -> None:
        if not verifiers:
            raise ValueError("至少要有一個 OIDC 提供者")
        self.verifiers = tuple(verifiers)
        self._by_issuer: dict[str, TokenVerifier] = {}
        for verifier in self.verifiers:
            for issuer in verifier.issuers:
                if issuer in self._by_issuer:
                    raise ValueError(f"OIDC 提供者的 issuer 重疊：{issuer}")
                self._by_issuer[issuer] = verifier

    def verify(self, token: str) -> TokenClaims:
        try:
            unverified = jwt.decode(token, options={"verify_signature": False})
        except jwt.PyJWTError:
            raise _invalid_token() from None
        issuer = unverified.get("iss")
        verifier = self._by_issuer.get(issuer) if isinstance(issuer, str) else None
        if verifier is None:
            raise _invalid_token()
        return verifier.verify(token)


def jwks_key_resolver(
    jwks_url: str,
    *,
    cache_seconds: int,
    timeout: float,
    refresh_cooldown_seconds: float = 60,
    clock: Callable[[], float] = time.monotonic,
) -> KeyResolver:
    """以 PyJWKClient 從 JWKS 端點取公鑰。

    JWK Set 快取 `cache_seconds` 秒。token 的 kid 不在快取裡時強制重抓一次（金鑰輪替），
    但距上次強制重抓不到 `refresh_cooldown_seconds` 秒就不重抓、直接視為無效 token，
    避免攻擊者每個請求帶一個亂編的 kid，讓我們不斷去打提供者的 JWKS。
    連線失敗仍是 PyJWKClientConnectionError（對外 503）。
    """
    client = jwt.PyJWKClient(
        jwks_url,
        cache_keys=False,
        cache_jwk_set=True,
        lifespan=cache_seconds,
        timeout=timeout,
    )
    lock = threading.Lock()
    last_forced_refresh: float | None = None

    def resolve(token: str) -> Any:
        nonlocal last_forced_refresh
        kid = jwt.get_unverified_header(token).get("kid")
        if not isinstance(kid, str) or not kid:
            raise jwt.PyJWKClientError("token 沒有 kid")
        key = client.match_kid(client.get_signing_keys(), kid)
        if key is None:
            with lock:
                # 等鎖的期間可能已有其他請求重抓過，先再查一次快取。
                key = client.match_kid(client.get_signing_keys(), kid)
                if key is None:
                    now = clock()
                    if (
                        last_forced_refresh is not None
                        and now - last_forced_refresh < refresh_cooldown_seconds
                    ):
                        raise jwt.PyJWKClientError("找不到對應 kid 的金鑰（重抓冷卻中）")
                    last_forced_refresh = now
                    key = client.match_kid(client.get_signing_keys(refresh=True), kid)
        if key is None:
            raise jwt.PyJWKClientError("找不到對應 kid 的金鑰")
        return key.key

    return resolve


def file_jwks_key_resolver(path: Path) -> KeyResolver:
    """本機開發用：從 file:// 指向的 jwks.json 取公鑰（scripts/dev_auth.py 產生）。

    PyJWKClient 只接受 http(s)，所以 file:// 另外處理；settings 只在 APP_ENV=local 允許 file://。
    每次都重讀檔案，重新產生金鑰後不必重啟 API。
    """

    def resolve(token: str) -> Any:
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError) as exc:
            raise jwt.PyJWKClientConnectionError(f"無法讀取 {path}") from exc
        kid = jwt.get_unverified_header(token).get("kid")
        for key in jwt.PyJWKSet.from_dict(data).keys:
            if key.key_id == kid:
                return key.key
        raise jwt.PyJWKClientError("找不到對應 kid 的金鑰")

    return resolve


def key_resolver_for(
    jwks_url: str,
    *,
    cache_seconds: int,
    timeout: float,
    refresh_cooldown_seconds: float = 60,
) -> KeyResolver:
    parsed = urlparse(jwks_url)
    if parsed.scheme == "file":
        return file_jwks_key_resolver(Path(unquote(parsed.path)))
    return jwks_key_resolver(
        jwks_url,
        cache_seconds=cache_seconds,
        timeout=timeout,
        refresh_cooldown_seconds=refresh_cooldown_seconds,
    )


def build_token_verifier(settings: Settings) -> MultiIssuerVerifier:
    """依設定的 OIDC 提供者建 verifier；每個提供者有自己的 JWKS resolver 與快取。"""
    return MultiIssuerVerifier(
        [
            TokenVerifier(
                issuer=provider.issuers,
                audience=provider.audiences,
                algorithms=settings.jwt_algorithms,
                key_resolver=key_resolver_for(
                    provider.jwks_url,
                    cache_seconds=settings.oidc_jwks_cache_seconds,
                    timeout=settings.dependency_timeout_seconds,
                    refresh_cooldown_seconds=settings.oidc_jwks_refresh_cooldown_seconds,
                ),
                leeway_seconds=settings.oidc_leeway_seconds,
            )
            for provider in settings.oidc_providers
        ]
    )


@lru_cache
def get_token_verifier() -> MultiIssuerVerifier:
    """FastAPI 依賴；JWKS 快取跟著這個單例。測試以 dependency_overrides 換成測試金鑰的 verifier。"""
    return build_token_verifier(get_settings())


def _bearer_token(request: Request) -> str | None:
    value = request.headers.get("authorization")
    if not value:
        return None
    scheme, _, token = value.partition(" ")
    if scheme.lower() != "bearer" or not token.strip():
        return None
    return token.strip()


def _authenticate(request: Request, verifier: SupportsVerify) -> TokenClaims:
    cached = getattr(request.state, _CLAIMS_STATE_KEY, None)
    if isinstance(cached, TokenClaims):
        return cached
    token = _bearer_token(request)
    if token is None:
        presented = "authorization" in request.headers
        raise AuthenticationError("unauthorized", _MSG_MISSING, token_presented=presented)
    claims = verifier.verify(token)
    setattr(request.state, _CLAIMS_STATE_KEY, claims)
    return claims


def require_authentication(
    request: Request, verifier: Annotated[SupportsVerify, Depends(get_token_verifier)]
) -> None:
    """app 層級依賴：除了 `@public` 端點外，一律要求有效 token（預設拒絕）。"""
    route = request.scope.get("route")
    endpoint = getattr(route, "endpoint", None)
    if endpoint is not None and is_public(endpoint):
        return
    _authenticate(request, verifier)


def get_token_claims(
    request: Request, verifier: Annotated[SupportsVerify, Depends(get_token_verifier)]
) -> TokenClaims:
    return _authenticate(request, verifier)


def get_current_user(
    claims: Annotated[TokenClaims, Depends(get_token_claims)],
    db: Annotated[Session, Depends(get_db_session)],
) -> User:
    """目前使用者；第一次登入時以 (正規 issuer, sub) 建立 users 列。

    只存 auth_issuer 與 auth_subject，不存 token 裡的 email、name 等個資。
    """
    identity = select(User).where(
        User.auth_issuer == claims.issuer, User.auth_subject == claims.subject
    )
    user = db.scalars(identity).one_or_none()
    if user is None:
        db.execute(
            insert(User)
            .values(auth_issuer=claims.issuer, auth_subject=claims.subject)
            .on_conflict_do_nothing(index_elements=[User.auth_issuer, User.auth_subject])
        )
        db.commit()
        user = db.scalars(identity).one()
    if user.status != "active":
        raise PermissionDeniedError("account_inactive", _MSG_INACTIVE)
    return user


CurrentUser = Annotated[User, Depends(get_current_user)]


def _owner_column(model: type[Base]) -> Any:
    column = inspect(model).columns.get("user_id")
    if column is None:
        raise TypeError(f"{model.__name__} 沒有 user_id 欄位，不能用使用者過濾")
    return column


def scope_to_user[ModelT: Base](
    statement: Select[ModelT], model: type[ModelT], user: User
) -> Select[ModelT]:
    """在查詢加上 `<model>.user_id = 目前使用者`。使用者資源的列表查詢一律經過這裡。"""
    return statement.where(_owner_column(model) == user.id)


def get_owned_or_404[ModelT: Base](
    db: Session, model: type[ModelT], resource_id: uuid.UUID, user: User
) -> ModelT:
    """以 id 取目前使用者擁有的資源；不存在或屬於他人都回 404（不透露是否存在）。"""
    primary_key = inspect(model).primary_key
    if len(primary_key) != 1:
        raise TypeError(f"{model.__name__} 不是單一主鍵，請改用 scope_to_user")
    statement = scope_to_user(select(model).where(primary_key[0] == resource_id), model, user)
    resource = db.scalars(statement).one_or_none()
    if resource is None:
        raise StarletteHTTPException(404, _MSG_NOT_FOUND)
    return resource
