"""多個 OIDC 提供者（Google ＋ Apple，issue #64）的 token 驗證測試，不需要資料庫。

JWKS 由 conftest 的 `jwks_server`（127.0.0.1 隨機埠）提供，走正式的 PyJWKClient（HTTP）路徑；
金鑰都在測試內動態產生，不含任何真實 client ID 或金鑰。
"""

import time
from collections.abc import Callable
from typing import Any

import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from pydantic import ValidationError

from app.auth import (
    MultiIssuerVerifier,
    TokenClaims,
    TokenVerifier,
    jwks_key_resolver,
)
from app.errors import AuthenticationError
from app.settings import APPLE_ISSUER, Settings
from scripts.dev_auth import generate_rsa_key, mint_token
from tests.conftest import JwksServer, make_multi_verifier

GOOGLE_ISSUER = "https://accounts.google.com"
GOOGLE_ISSUER_ALIAS = "accounts.google.com"
GOOGLE_ISSUERS = f"{GOOGLE_ISSUER},{GOOGLE_ISSUER_ALIAS}"
# 假的 client ID／bundle id，不是任何真實值。
GOOGLE_AUDIENCE = "web-client-id.test.invalid"
APPLE_AUDIENCE = "invalid.test.posego"

GOOGLE_PATH = "/google.json"
APPLE_PATH = "/apple.json"
GOOGLE_KID = "google-kid-1"
APPLE_KID = "apple-kid-1"


@pytest.fixture(scope="module")
def google_key() -> rsa.RSAPrivateKey:
    return generate_rsa_key()


@pytest.fixture(scope="module")
def apple_key() -> rsa.RSAPrivateKey:
    return generate_rsa_key()


@pytest.fixture
def providers(
    jwks_server: JwksServer, google_key: rsa.RSAPrivateKey, apple_key: rsa.RSAPrivateKey
) -> JwksServer:
    jwks_server.set_keys(GOOGLE_PATH, [(google_key, GOOGLE_KID)])
    jwks_server.set_keys(APPLE_PATH, [(apple_key, APPLE_KID)])
    return jwks_server


VerifierFactory = Callable[..., MultiIssuerVerifier]


@pytest.fixture
def make_verifier(providers: JwksServer) -> VerifierFactory:
    def factory(**overrides: Any) -> MultiIssuerVerifier:
        options: dict[str, Any] = {
            "issuer": GOOGLE_ISSUERS,
            "audience": GOOGLE_AUDIENCE,
            "jwks_url": providers.url(GOOGLE_PATH),
            "apple_audience": APPLE_AUDIENCE,
            "apple_jwks_url": providers.url(APPLE_PATH),
        }
        options.update(overrides)
        return make_multi_verifier(**options)

    return factory


def google_token(key: rsa.RSAPrivateKey, **overrides: Any) -> str:
    options: dict[str, Any] = {
        "kid": GOOGLE_KID,
        "issuer": GOOGLE_ISSUER,
        "audience": GOOGLE_AUDIENCE,
        "subject": "109876543210987654321",
    }
    options.update(overrides)
    return mint_token(key, **options)


def apple_token(key: rsa.RSAPrivateKey, **overrides: Any) -> str:
    options: dict[str, Any] = {
        "kid": APPLE_KID,
        "issuer": APPLE_ISSUER,
        "audience": APPLE_AUDIENCE,
        "subject": "000123.0123456789abcdef0123456789abcdef.0123",
    }
    options.update(overrides)
    return mint_token(key, **options)


def rejected_code(verifier: MultiIssuerVerifier, token: str) -> str:
    with pytest.raises(AuthenticationError) as exc:
        verifier.verify(token)
    return exc.value.code


# --- 通過的情況 ---


def test_google_token_accepted_with_canonical_issuer(
    make_verifier: VerifierFactory, google_key: rsa.RSAPrivateKey
) -> None:
    claims = make_verifier().verify(google_token(google_key))
    assert isinstance(claims, TokenClaims)
    assert claims.issuer == GOOGLE_ISSUER
    assert claims.subject == "109876543210987654321"


def test_google_issuer_alias_maps_to_canonical_issuer(
    make_verifier: VerifierFactory, google_key: rsa.RSAPrivateKey
) -> None:
    claims = make_verifier().verify(google_token(google_key, issuer=GOOGLE_ISSUER_ALIAS))
    assert claims.issuer == GOOGLE_ISSUER
    assert claims.claims["iss"] == GOOGLE_ISSUER_ALIAS


def test_apple_token_accepted(make_verifier: VerifierFactory, apple_key: rsa.RSAPrivateKey) -> None:
    claims = make_verifier().verify(apple_token(apple_key))
    assert claims.issuer == APPLE_ISSUER
    assert claims.subject.startswith("000123.")


def test_any_configured_audience_is_accepted(
    make_verifier: VerifierFactory, google_key: rsa.RSAPrivateKey
) -> None:
    verifier = make_verifier(audience=f"{GOOGLE_AUDIENCE},ios-client-id.test.invalid")
    token = google_token(google_key, audience="ios-client-id.test.invalid")
    assert verifier.verify(token).issuer == GOOGLE_ISSUER


# --- 拒絕的情況 ---


def test_unknown_issuer_rejected_without_network(
    make_verifier: VerifierFactory, providers: JwksServer, google_key: rsa.RSAPrivateKey
) -> None:
    verifier = make_verifier()
    token = google_token(google_key, issuer="https://evil.example")
    assert rejected_code(verifier, token) == "invalid_token"
    assert providers.hits[GOOGLE_PATH] == 0
    assert providers.hits[APPLE_PATH] == 0
    assert sum(providers.hits.values()) == 0


@pytest.mark.parametrize(
    ("issuer", "audience", "key_name"),
    [
        (GOOGLE_ISSUER, "someone-else.test.invalid", "google"),
        (GOOGLE_ISSUER, APPLE_AUDIENCE, "google"),  # Google 的 iss 搭配 Apple 的 aud
        (APPLE_ISSUER, GOOGLE_AUDIENCE, "apple"),  # Apple 的 iss 搭配 Google 的 aud
    ],
)
def test_audience_mismatch_rejected(
    make_verifier: VerifierFactory,
    google_key: rsa.RSAPrivateKey,
    apple_key: rsa.RSAPrivateKey,
    issuer: str,
    audience: str,
    key_name: str,
) -> None:
    key, kid = (google_key, GOOGLE_KID) if key_name == "google" else (apple_key, APPLE_KID)
    token = mint_token(key, kid=kid, issuer=issuer, audience=audience, subject="s")
    assert rejected_code(make_verifier(), token) == "invalid_token"


def test_expired_token_rejected(
    make_verifier: VerifierFactory, apple_key: rsa.RSAPrivateKey
) -> None:
    token = apple_token(apple_key, now=int(time.time()) - 3600, ttl_seconds=600)
    assert rejected_code(make_verifier(), token) == "token_expired"


@pytest.mark.parametrize("kid", [APPLE_KID, GOOGLE_KID])
def test_apple_key_cannot_sign_google_token(
    make_verifier: VerifierFactory, apple_key: rsa.RSAPrivateKey, kid: str
) -> None:
    # 不同提供者的金鑰不能互通：宣稱 Google 的 iss，就只用 Google 的 JWKS 驗。
    token = google_token(apple_key, kid=kid)
    assert rejected_code(make_verifier(), token) == "invalid_token"


def test_apple_disabled_rejects_apple_token(
    make_verifier: VerifierFactory, providers: JwksServer, apple_key: rsa.RSAPrivateKey
) -> None:
    verifier = make_verifier(apple_audience=None)
    assert rejected_code(verifier, apple_token(apple_key)) == "invalid_token"
    assert providers.hits[APPLE_PATH] == 0


@pytest.mark.parametrize("token", ["not-a-jwt", "a.b.c", ""])
def test_malformed_token_rejected(make_verifier: VerifierFactory, token: str) -> None:
    assert rejected_code(make_verifier(), token) == "invalid_token"


def test_non_string_issuer_rejected(
    make_verifier: VerifierFactory, google_key: rsa.RSAPrivateKey
) -> None:
    import json

    import jwt

    # PyJWT 編碼時就會擋非字串的 iss，所以直接簽原始 payload。
    now = int(time.time())
    payload = {
        "iss": [GOOGLE_ISSUER],
        "aud": GOOGLE_AUDIENCE,
        "sub": "s",
        "iat": now,
        "exp": now + 600,
    }
    token = jwt.PyJWS().encode(
        json.dumps(payload).encode(), google_key, algorithm="RS256", headers={"kid": GOOGLE_KID}
    )
    assert rejected_code(make_verifier(), token) == "invalid_token"


# --- JWKS 金鑰輪替與重抓冷卻 ---


def test_unknown_kid_triggers_one_refetch(
    make_verifier: VerifierFactory, providers: JwksServer, google_key: rsa.RSAPrivateKey
) -> None:
    verifier = make_verifier()
    # 第一次請求用現有金鑰：抓一次 JWKS 並快取。
    verifier.verify(google_token(google_key))
    assert providers.hits[GOOGLE_PATH] == 1

    # 提供者輪替金鑰：新 kid 不在快取裡，強制重抓一次後驗證通過。
    rotated = generate_rsa_key()
    providers.set_keys(GOOGLE_PATH, [(google_key, GOOGLE_KID), (rotated, "google-kid-2")])
    claims = verifier.verify(google_token(rotated, kid="google-kid-2"))
    assert claims.issuer == GOOGLE_ISSUER
    assert providers.hits[GOOGLE_PATH] == 2


def test_unknown_kid_refetch_has_cooldown(
    make_verifier: VerifierFactory, providers: JwksServer, google_key: rsa.RSAPrivateKey
) -> None:
    verifier = make_verifier(refresh_cooldown_seconds=60)
    for kid in ("made-up-kid-1", "made-up-kid-2"):
        assert rejected_code(verifier, google_token(google_key, kid=kid)) == "invalid_token"
    # 第一次：載入快取 1 次＋強制重抓 1 次；第二次在冷卻期內，不再重抓。
    assert providers.hits[GOOGLE_PATH] == 2


def test_refetch_allowed_again_after_cooldown(
    providers: JwksServer, google_key: rsa.RSAPrivateKey
) -> None:
    now = [1000.0]
    resolve = jwks_key_resolver(
        providers.url(GOOGLE_PATH),
        cache_seconds=300,
        timeout=2.0,
        refresh_cooldown_seconds=60,
        clock=lambda: now[0],
    )
    token = google_token(google_key, kid="made-up-kid")
    for _ in range(2):
        with pytest.raises(Exception, match="kid"):
            resolve(token)
    assert providers.hits[GOOGLE_PATH] == 2
    now[0] += 61
    with pytest.raises(Exception, match="kid"):
        resolve(token)
    assert providers.hits[GOOGLE_PATH] == 3


def test_token_without_kid_rejected(
    make_verifier: VerifierFactory, providers: JwksServer, google_key: rsa.RSAPrivateKey
) -> None:
    import jwt

    claims = {
        "iss": GOOGLE_ISSUER,
        "aud": GOOGLE_AUDIENCE,
        "sub": "s",
        "iat": int(time.time()),
        "exp": int(time.time()) + 600,
    }
    token = jwt.encode(claims, google_key, algorithm="RS256")
    assert rejected_code(make_verifier(), token) == "invalid_token"
    assert providers.hits[GOOGLE_PATH] == 0


def test_multi_issuer_verifier_rejects_overlapping_issuers() -> None:
    def verifier(issuer: tuple[str, ...]) -> TokenVerifier:
        return TokenVerifier(
            issuer=issuer, audience="a", algorithms=["RS256"], key_resolver=lambda _: None
        )

    with pytest.raises(ValueError, match="重疊"):
        MultiIssuerVerifier([verifier(("x", "y")), verifier(("y",))])
    with pytest.raises(ValueError):
        MultiIssuerVerifier([])


# --- 設定 ---


def _settings(**overrides: Any) -> Settings:
    values: dict[str, Any] = {
        "database_url": "postgresql+psycopg://u:p@db.invalid/x",
        "redis_url": "redis://cache.invalid:6379/0",
        "oidc_issuer": GOOGLE_ISSUERS,
        "oidc_audience": GOOGLE_AUDIENCE,
        "oidc_jwks_url": "https://www.googleapis.com/oauth2/v3/certs",
        "_env_file": None,
    }
    values.update(overrides)
    return Settings(**values)


def test_settings_parse_comma_separated_lists() -> None:
    settings = _settings(
        oidc_issuer=f" {GOOGLE_ISSUER} , {GOOGLE_ISSUER_ALIAS} ,",
        oidc_audience=f"{GOOGLE_AUDIENCE}, ios-client-id.test.invalid",
        oidc_apple_audience=f"{APPLE_AUDIENCE}, {APPLE_AUDIENCE}.widget",
    )
    primary, apple = settings.oidc_providers
    assert primary.name == "primary"
    assert primary.issuers == (GOOGLE_ISSUER, GOOGLE_ISSUER_ALIAS)
    assert primary.audiences == (GOOGLE_AUDIENCE, "ios-client-id.test.invalid")
    assert apple.name == "apple"
    assert apple.issuers == (APPLE_ISSUER,)
    assert apple.audiences == (APPLE_AUDIENCE, f"{APPLE_AUDIENCE}.widget")
    assert apple.jwks_url == "https://appleid.apple.com/auth/keys"


@pytest.mark.parametrize("apple_audience", [None, "", " , "])
def test_settings_without_apple_has_one_provider(apple_audience: str | None) -> None:
    providers = _settings(oidc_apple_audience=apple_audience).oidc_providers
    assert [p.name for p in providers] == ["primary"]


@pytest.mark.parametrize("field", ["oidc_issuer", "oidc_audience"])
@pytest.mark.parametrize("value", ["", " , "])
def test_settings_require_issuer_and_audience(field: str, value: str) -> None:
    with pytest.raises(ValidationError):
        _settings(**{field: value})


def test_settings_reject_overlapping_issuers() -> None:
    with pytest.raises(ValidationError, match="重疊"):
        _settings(oidc_issuer=f"{GOOGLE_ISSUER},{APPLE_ISSUER}", oidc_apple_audience="x")
    # Apple 沒啟用時不算重疊。
    assert _settings(oidc_issuer=APPLE_ISSUER).oidc_providers[0].issuers == (APPLE_ISSUER,)


def test_settings_require_https_apple_jwks_outside_local() -> None:
    http = "http://appleid.example/auth/keys"
    assert _settings(oidc_apple_audience="x", oidc_apple_jwks_url=http)  # local 允許
    with pytest.raises(ValidationError, match="OIDC_APPLE_JWKS_URL"):
        _settings(
            oidc_apple_audience="x",
            oidc_apple_jwks_url=http,
            app_env="production",
            consent_subject_key="test-only-consent-subject-key-0123456789",
        )


@pytest.mark.parametrize("value", [-1, 3601])
def test_settings_reject_invalid_refresh_cooldown(value: int) -> None:
    with pytest.raises(ValidationError):
        _settings(oidc_jwks_refresh_cooldown_seconds=value)
