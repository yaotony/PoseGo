"""OIDC／JWT 身分驗證與預設拒絕授權。

- 預設拒絕：`require_authentication` 掛在 app 層級（`create_app` 的 `dependencies`），
  所有路由都要帶有效的 Bearer token；只有以 `@public` 標記的端點例外
  （目前只有 /health、/ready、/api/v1/meta）。新端點不加註就需要登入。
- token 驗證：以 OIDC 提供者的 JWKS 驗簽章（演算法白名單，不接受 HS*／none），
  並檢查 iss、aud、exp、iat、sub。JWKS 由 PyJWKClient 快取，遇到未知 kid 會重新抓取（金鑰輪替）。
- 使用者：`get_current_user` 依 token 的 `sub` 對應 `users.auth_subject`，第一次出現時建立；
  帳號不是 active 回 403。不從 token 存 email 等個資。
- 使用者資源：一律用 `scope_to_user` / `get_owned_or_404` 以目前使用者過濾，
  他人資源回 404（不透露資源是否存在），防 IDOR。
"""

import json
import uuid
from collections.abc import Callable
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path
from typing import Annotated, Any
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
from app.settings import get_settings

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


class TokenVerifier:
    def __init__(
        self,
        *,
        issuer: str,
        audience: str,
        algorithms: list[str],
        key_resolver: KeyResolver,
        leeway_seconds: int = 0,
    ) -> None:
        self.issuer = issuer
        self.audience = audience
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
                audience=self.audience,
                issuer=self.issuer,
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
        return TokenClaims(subject=subject, claims=claims)


def jwks_key_resolver(jwks_url: str, *, cache_seconds: int, timeout: float) -> KeyResolver:
    """以 PyJWKClient 從 JWKS 端點取公鑰：快取 JWK Set，遇到未知 kid 會重抓一次（金鑰輪替）。"""
    client = jwt.PyJWKClient(
        jwks_url,
        cache_keys=True,
        cache_jwk_set=True,
        lifespan=cache_seconds,
        timeout=timeout,
    )

    def resolve(token: str) -> Any:
        return client.get_signing_key_from_jwt(token).key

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


def key_resolver_for(jwks_url: str, *, cache_seconds: int, timeout: float) -> KeyResolver:
    parsed = urlparse(jwks_url)
    if parsed.scheme == "file":
        return file_jwks_key_resolver(Path(unquote(parsed.path)))
    return jwks_key_resolver(jwks_url, cache_seconds=cache_seconds, timeout=timeout)


@lru_cache
def get_token_verifier() -> TokenVerifier:
    """FastAPI 依賴；JWKS 快取跟著這個單例。測試以 dependency_overrides 換成測試金鑰的 verifier。"""
    settings = get_settings()
    return TokenVerifier(
        issuer=settings.oidc_issuer,
        audience=settings.oidc_audience,
        algorithms=settings.jwt_algorithms,
        key_resolver=key_resolver_for(
            settings.oidc_jwks_url,
            cache_seconds=settings.oidc_jwks_cache_seconds,
            timeout=settings.dependency_timeout_seconds,
        ),
        leeway_seconds=settings.oidc_leeway_seconds,
    )


def _bearer_token(request: Request) -> str | None:
    value = request.headers.get("authorization")
    if not value:
        return None
    scheme, _, token = value.partition(" ")
    if scheme.lower() != "bearer" or not token.strip():
        return None
    return token.strip()


def _authenticate(request: Request, verifier: TokenVerifier) -> TokenClaims:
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
    request: Request, verifier: Annotated[TokenVerifier, Depends(get_token_verifier)]
) -> None:
    """app 層級依賴：除了 `@public` 端點外，一律要求有效 token（預設拒絕）。"""
    route = request.scope.get("route")
    endpoint = getattr(route, "endpoint", None)
    if endpoint is not None and is_public(endpoint):
        return
    _authenticate(request, verifier)


def get_token_claims(
    request: Request, verifier: Annotated[TokenVerifier, Depends(get_token_verifier)]
) -> TokenClaims:
    return _authenticate(request, verifier)


def get_current_user(
    claims: Annotated[TokenClaims, Depends(get_token_claims)],
    db: Annotated[Session, Depends(get_db_session)],
) -> User:
    """目前使用者；第一次登入時以 `sub` 建立 users 列（只存 auth_subject）。"""
    user = db.scalars(select(User).where(User.auth_subject == claims.subject)).one_or_none()
    if user is None:
        db.execute(
            insert(User)
            .values(auth_subject=claims.subject)
            .on_conflict_do_nothing(index_elements=[User.auth_subject])
        )
        db.commit()
        user = db.scalars(select(User).where(User.auth_subject == claims.subject)).one()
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
