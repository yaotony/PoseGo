import io
import json
import re
import uuid

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.checks import DependencyChecks, get_dependency_checks


def _ok(_: object) -> None:
    return None


def _fail(_: object) -> None:
    raise ConnectionError("postgresql://u:secret-pw@db.invalid:5432/x refused")


def _override(app: FastAPI, *, database=_ok, redis=_ok) -> None:  # type: ignore[no-untyped-def]
    app.dependency_overrides[get_dependency_checks] = lambda: DependencyChecks(
        database=database, redis=redis
    )


def _assert_envelope(resp_json: dict, code: str, request_id: str) -> dict:  # type: ignore[type-arg]
    assert set(resp_json) == {"error"}
    err = resp_json["error"]
    assert set(err) == {"code", "message", "request_id"}
    assert err["code"] == code
    assert err["request_id"] == request_id
    return err  # type: ignore[no-any-return]


def test_health_ok_without_dependencies(app: FastAPI, client: TestClient) -> None:
    _override(app, database=_fail, redis=_fail)
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok", "service": "posego-api"}


def test_ready_ok(client: TestClient) -> None:
    r = client.get("/ready")
    assert r.status_code == 200
    assert r.json()["status"] == "ready"


def test_ready_database_failure(app: FastAPI, client: TestClient) -> None:
    _override(app, database=_fail)
    r = client.get("/ready")
    assert r.status_code == 503
    err = _assert_envelope(r.json(), "not_ready", r.headers["X-Request-ID"])
    assert "PostgreSQL" in err["message"]
    assert "secret-pw" not in r.text and "db.invalid" not in r.text


def test_ready_redis_failure(app: FastAPI, client: TestClient) -> None:
    _override(app, redis=_fail)
    r = client.get("/ready")
    assert r.status_code == 503
    err = _assert_envelope(r.json(), "not_ready", r.headers["X-Request-ID"])
    assert "Redis" in err["message"]


def test_meta(client: TestClient) -> None:
    r = client.get("/api/v1/meta")
    assert r.status_code == 200
    assert r.json() == {"product": "PoseGo", "api_version": "v1"}


def test_not_found_uses_envelope(client: TestClient) -> None:
    r = client.get("/nope")
    assert r.status_code == 404
    _assert_envelope(r.json(), "not_found", r.headers["X-Request-ID"])


def test_validation_error_envelope(client: TestClient) -> None:
    r = client.post("/_test/validate", json={"name": "x", "age": "not-a-number"})
    assert r.status_code == 422
    err = _assert_envelope(r.json(), "validation_error", r.headers["X-Request-ID"])
    assert "body.age" in err["message"]


def test_unexpected_exception_envelope_hides_details(client: TestClient) -> None:
    r = client.get("/_test/boom")
    assert r.status_code == 500
    err = _assert_envelope(r.json(), "internal_error", r.headers["X-Request-ID"])
    assert "secret-trace-detail" not in r.text
    assert "Traceback" not in r.text
    assert "RuntimeError" not in err["message"]


def test_request_id_generated(client: TestClient) -> None:
    r = client.get("/health")
    assert str(uuid.UUID(r.headers["X-Request-ID"], version=4)) == r.headers["X-Request-ID"]


def test_request_id_reused(client: TestClient) -> None:
    r = client.get("/health", headers={"X-Request-ID": "client-req-123"})
    assert r.headers["X-Request-ID"] == "client-req-123"


def test_invalid_request_id_replaced(client: TestClient) -> None:
    r = client.get("/health", headers={"X-Request-ID": "bad id\twith spaces"})
    assert re.fullmatch(r"[0-9a-f-]{36}", r.headers["X-Request-ID"])


def test_request_id_reused_in_error_envelope(client: TestClient) -> None:
    r = client.get("/nope", headers={"X-Request-ID": "abc-1"})
    assert r.json()["error"]["request_id"] == "abc-1"
    assert r.headers["X-Request-ID"] == "abc-1"


def _records(stream: io.StringIO) -> list[dict]:  # type: ignore[type-arg]
    return [json.loads(line) for line in stream.getvalue().splitlines() if line.strip()]


def test_access_log_is_json_with_required_fields(
    client: TestClient, log_stream: io.StringIO
) -> None:
    client.get("/api/v1/meta", headers={"X-Request-ID": "log-1"})
    rec = next(r for r in _records(log_stream) if r["request_id"] == "log-1")
    assert rec["method"] == "GET"
    assert rec["path"] == "/api/v1/meta"
    assert rec["status"] == 200
    assert isinstance(rec["duration_ms"], (int, float))
    assert rec["level"] == "INFO"
    assert "timestamp" in rec


def test_log_excludes_body_token_and_trace(client: TestClient, log_stream: io.StringIO) -> None:
    client.post(
        "/_test/validate",
        json={"name": "body-secret-value", "age": 1},
        headers={"Authorization": "Bearer tok-secret-123"},
    )
    client.get("/_test/boom", headers={"Authorization": "Bearer tok-secret-123"})
    text = log_stream.getvalue()
    assert text
    for forbidden in (
        "body-secret-value",
        "tok-secret-123",
        "Bearer",
        "secret-trace-detail",
        "abc123",
        "Traceback",
    ):
        assert forbidden not in text
    boom = next(r for r in _records(log_stream) if r["path"] == "/_test/boom")
    assert boom["status"] == 500
    assert boom["level"] == "ERROR"
    assert boom["error_type"] == "RuntimeError"


def test_settings_missing_required_fails_with_reason(monkeypatch: pytest.MonkeyPatch) -> None:
    from app.settings import Settings, SettingsError, get_settings

    monkeypatch.delenv("DATABASE_URL")
    monkeypatch.delenv("REDIS_URL")
    monkeypatch.setitem(Settings.model_config, "env_file", None)
    get_settings.cache_clear()
    try:
        with pytest.raises(SettingsError) as exc:
            get_settings()
        assert "DATABASE_URL" in str(exc.value)
        assert "REDIS_URL" in str(exc.value)
    finally:
        get_settings.cache_clear()
