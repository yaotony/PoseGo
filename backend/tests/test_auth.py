"""OIDC／JWT 驗證與預設拒絕（不需要資料庫）。"""

import base64
import io
import json
import time
import uuid
from typing import Any

import jwt
import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.auth import get_token_verifier, scope_to_user
from app.db.models import CaptureSession, Pose, User
from scripts.dev_auth import generate_rsa_key
from tests.conftest import TEST_AUDIENCE, TEST_ISSUER, TEST_KID, TokenFactory, make_verifier

PROTECTED = "/_test/whoami"


def bearer(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _assert_401(resp: Any, code: str, *, invalid_token: bool) -> dict[str, Any]:
    assert resp.status_code == 401
    body = resp.json()
    assert set(body) == {"error"}
    assert set(body["error"]) == {"code", "message", "request_id"}
    assert body["error"]["code"] == code
    assert body["error"]["request_id"] == resp.headers["X-Request-ID"]
    expected = 'Bearer error="invalid_token"' if invalid_token else "Bearer"
    assert resp.headers["WWW-Authenticate"] == expected
    return body["error"]  # type: ignore[no-any-return]


# --- 預設拒絕 ---


def test_valid_token_is_accepted(client: TestClient, make_token: TokenFactory) -> None:
    r = client.get(PROTECTED, headers=bearer(make_token("user-a")))
    assert r.status_code == 200
    assert r.json() == {"sub": "user-a"}


def test_unannotated_endpoint_requires_token(client: TestClient) -> None:
    _assert_401(client.get(PROTECTED), "unauthorized", invalid_token=False)


def test_included_router_endpoint_requires_token(
    client: TestClient, make_token: TokenFactory
) -> None:
    path = "/api/v1/_test/router-probe"
    _assert_401(client.get(path), "unauthorized", invalid_token=False)
    assert client.get(path, headers=bearer(make_token())).status_code == 200


def test_claims_dependency_requires_token(client: TestClient, make_token: TokenFactory) -> None:
    _assert_401(client.get("/_test/claims"), "unauthorized", invalid_token=False)
    r = client.get("/_test/claims", headers=bearer(make_token("user-b")))
    assert r.json() == {"sub": "user-b"}


@pytest.mark.parametrize("path", ["/health", "/ready", "/api/v1/meta"])
def test_public_endpoints_need_no_token(client: TestClient, path: str) -> None:
    assert client.get(path).status_code == 200
    # 公開端點不驗 token，帶壞的 token 也不影響。
    assert client.get(path, headers=bearer("garbage")).status_code == 200


def test_unknown_path_still_404(client: TestClient) -> None:
    assert client.get("/api/v1/nope").status_code == 404


@pytest.mark.parametrize(
    "header",
    ["Basic dXNlcjpwYXNz", "Bearer", "Bearer   ", "token-without-scheme"],
)
def test_malformed_authorization_header(client: TestClient, header: str) -> None:
    _assert_401(
        client.get(PROTECTED, headers={"Authorization": header}),
        "unauthorized",
        invalid_token=True,
    )


# --- token 驗證失敗 ---


def test_expired_token(client: TestClient, make_token: TokenFactory) -> None:
    token = make_token(now=int(time.time()) - 7200, ttl_seconds=3600)
    err = _assert_401(
        client.get(PROTECTED, headers=bearer(token)), "token_expired", invalid_token=True
    )
    assert "過期" in err["message"]


def test_wrong_signature(client: TestClient, make_token: TokenFactory) -> None:
    # 同一個 kid，但用另一把私鑰簽：簽章驗不過。
    token = make_token(key=generate_rsa_key())
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


def test_tampered_payload(client: TestClient, make_token: TokenFactory) -> None:
    header, payload, signature = make_token("user-a").split(".")
    claims = json.loads(base64.urlsafe_b64decode(payload + "=="))
    claims["sub"] = "user-admin"
    forged = base64.urlsafe_b64encode(json.dumps(claims).encode()).rstrip(b"=").decode()
    token = f"{header}.{forged}.{signature}"
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


def test_audience_mismatch(client: TestClient, make_token: TokenFactory) -> None:
    token = make_token(audience="some-other-api")
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


def test_issuer_mismatch(client: TestClient, make_token: TokenFactory) -> None:
    token = make_token(issuer="https://evil.example/")
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


def test_unknown_kid(client: TestClient, make_token: TokenFactory) -> None:
    token = make_token(kid="not-in-jwks")
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


def test_alg_none_rejected(client: TestClient) -> None:
    now = int(time.time())
    claims = {"iss": TEST_ISSUER, "aud": TEST_AUDIENCE, "sub": "x", "iat": now, "exp": now + 60}
    token = jwt.encode(claims, None, algorithm="none", headers={"kid": TEST_KID})
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


def test_hs256_rejected(client: TestClient) -> None:
    now = int(time.time())
    claims = {"iss": TEST_ISSUER, "aud": TEST_AUDIENCE, "sub": "x", "iat": now, "exp": now + 60}
    token = jwt.encode(claims, "hs256-test-only-shared-key-0123456789", algorithm="HS256")
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


@pytest.mark.parametrize("missing", ["sub", "exp", "iat"])
def test_required_claims(client: TestClient, signing_key: Any, missing: str) -> None:
    now = int(time.time())
    claims = {"iss": TEST_ISSUER, "aud": TEST_AUDIENCE, "sub": "x", "iat": now, "exp": now + 60}
    del claims[missing]
    # 簽章正確，但缺必要欄位。
    token = jwt.encode(claims, signing_key, algorithm="RS256", headers={"kid": TEST_KID})
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


def test_overlong_subject_rejected(client: TestClient, make_token: TokenFactory) -> None:
    token = make_token("x" * 256)
    _assert_401(client.get(PROTECTED, headers=bearer(token)), "invalid_token", invalid_token=True)


def test_jwks_unreachable_is_503(
    app: FastAPI, client: TestClient, make_token: TokenFactory
) -> None:
    verifier = make_verifier("http://127.0.0.1:9/jwks.json")  # 沒有服務的埠
    app.dependency_overrides[get_token_verifier] = lambda: verifier
    r = client.get(PROTECTED, headers=bearer(make_token()))
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "auth_unavailable"


def test_file_jwks_for_local_development(
    app: FastAPI, client: TestClient, make_token: TokenFactory, jwks_file_url: str
) -> None:
    verifier = make_verifier(jwks_file_url)
    app.dependency_overrides[get_token_verifier] = lambda: verifier
    assert client.get(PROTECTED, headers=bearer(make_token())).status_code == 200


def test_missing_jwks_file_is_503(
    app: FastAPI, client: TestClient, make_token: TokenFactory, tmp_path: Any
) -> None:
    verifier = make_verifier((tmp_path / "missing.json").as_uri())
    app.dependency_overrides[get_token_verifier] = lambda: verifier
    assert client.get(PROTECTED, headers=bearer(make_token())).status_code == 503


def test_token_not_written_to_log(
    client: TestClient, make_token: TokenFactory, log_stream: io.StringIO
) -> None:
    token = make_token("user-log")
    client.get(PROTECTED, headers=bearer(token))
    client.get(PROTECTED, headers=bearer(token + "x"))
    text = log_stream.getvalue()
    assert text
    assert token.split(".")[1] not in text
    assert "user-log" not in text


# --- OpenAPI ---


def test_generated_openapi_marks_security(app: FastAPI) -> None:
    app.openapi_schema = None
    schema = app.openapi()
    assert schema["components"]["securitySchemes"]["bearerAuth"] == {
        "type": "http",
        "scheme": "bearer",
        "bearerFormat": "JWT",
    }
    for path in ("/health", "/ready", "/api/v1/meta"):
        assert schema["paths"][path]["get"]["security"] == []
    protected = schema["paths"][PROTECTED]["get"]
    assert protected["security"] == [{"bearerAuth": []}]
    assert {"401", "403", "503"} <= set(protected["responses"])
    router_probe = schema["paths"]["/api/v1/_test/router-probe"]["get"]
    assert router_probe["security"] == [{"bearerAuth": []}]
    ref = protected["responses"]["401"]["content"]["application/json"]["schema"]["$ref"]
    assert ref == "#/components/schemas/ErrorEnvelope"
    assert "ErrorEnvelope" in schema["components"]["schemas"]


# --- 使用者過濾 helper ---


def test_scope_to_user_adds_owner_filter() -> None:
    from sqlalchemy import select

    user = User(id=uuid.uuid4(), auth_subject="s")
    stmt = scope_to_user(select(CaptureSession), CaptureSession, user)
    assert "sessions.user_id = " in str(stmt)


def test_scope_to_user_rejects_model_without_owner() -> None:
    from sqlalchemy import select

    with pytest.raises(TypeError):
        scope_to_user(select(Pose), Pose, User(auth_subject="s"))


# --- 設定 ---


def _settings(**overrides: Any) -> Any:
    from app.settings import Settings

    values: dict[str, Any] = {
        "database_url": "postgresql+psycopg://u:p@db.invalid/x",
        "redis_url": "redis://cache.invalid:6379/0",
        "oidc_issuer": TEST_ISSUER,
        "oidc_audience": TEST_AUDIENCE,
        "oidc_jwks_url": "https://issuer.test.invalid/jwks.json",
        "_env_file": None,
    }
    values.update(overrides)
    return Settings(**values)


@pytest.mark.parametrize("algorithms", ["HS256", "none", "RS256,HS512", ""])
def test_settings_reject_unsafe_algorithms(algorithms: str) -> None:
    with pytest.raises(ValidationError):
        _settings(oidc_algorithms=algorithms)


def test_settings_accept_asymmetric_algorithms() -> None:
    assert _settings(oidc_algorithms="RS256, ES256").jwt_algorithms == ["RS256", "ES256"]


@pytest.mark.parametrize("url", ["file:///tmp/jwks.json", "http://idp.example/jwks"])
def test_settings_require_https_jwks_outside_local(url: str) -> None:
    assert _settings(oidc_jwks_url=url).oidc_jwks_url == url  # local 允許
    with pytest.raises(ValidationError):
        _settings(oidc_jwks_url=url, app_env="production")


def test_settings_missing_oidc_fails_with_reason(monkeypatch: pytest.MonkeyPatch) -> None:
    from app.settings import Settings, SettingsError, get_settings

    for name in ("OIDC_ISSUER", "OIDC_AUDIENCE", "OIDC_JWKS_URL"):
        monkeypatch.delenv(name)
    monkeypatch.setitem(Settings.model_config, "env_file", None)
    get_settings.cache_clear()
    try:
        with pytest.raises(SettingsError) as exc:
            get_settings()
        for name in ("OIDC_ISSUER", "OIDC_AUDIENCE", "OIDC_JWKS_URL"):
            assert name in str(exc.value)
    finally:
        get_settings.cache_clear()


# --- 本機開發金鑰流程（scripts/dev_auth.py）---


def test_dev_auth_init_and_token_roundtrip(
    tmp_path: Any, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    from scripts import dev_auth

    key_dir = tmp_path / "dev-auth"
    assert dev_auth.main(["--dir", str(key_dir), "init"]) == 0
    assert dev_auth.main(["--dir", str(key_dir), "init"]) == 1  # 不覆寫既有金鑰
    assert (key_dir / dev_auth.PRIVATE_KEY_FILE).stat().st_mode & 0o077 == 0
    capsys.readouterr()

    monkeypatch.setenv("OIDC_ISSUER", TEST_ISSUER)
    monkeypatch.setenv("OIDC_AUDIENCE", TEST_AUDIENCE)
    assert dev_auth.main(["--dir", str(key_dir), "token", "--sub", "dev-user"]) == 0
    token = capsys.readouterr().out.strip()

    claims = make_verifier((key_dir / dev_auth.JWKS_FILE).as_uri()).verify(token)
    assert claims.subject == "dev-user"
