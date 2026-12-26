"""OpenAPI 合約與程式一致性：同一個比對函式也在 pytest 執行，讓 `uv run pytest` 擋差異。"""

import copy
from functools import cache
from typing import Any

import pytest

from scripts.check_openapi import compare, load_contract, load_generated

Doc = dict[str, Any]


@pytest.fixture(scope="module")
def contract() -> Doc:
    return load_contract()


@pytest.fixture
def generated() -> Doc:
    return copy.deepcopy(_generated())


@cache
def _generated() -> Doc:
    return load_generated()


def test_contract_matches_code(contract: Doc, generated: Doc) -> None:
    assert compare(contract, generated) == []


def test_meta_response_gains_required_field(contract: Doc, generated: Doc) -> None:
    schema = generated["components"]["schemas"]["MetaResponse"]
    schema["properties"]["extra"] = {"type": "string"}
    schema["required"].append("extra")
    diffs = compare(contract, generated)
    assert any("GET /api/v1/meta 200" in d and "extra" in d for d in diffs)


def test_meta_status_code_changed(contract: Doc, generated: Doc) -> None:
    responses = generated["paths"]["/api/v1/meta"]["get"]["responses"]
    responses["201"] = responses.pop("200")
    diffs = compare(contract, generated)
    assert any("GET /api/v1/meta：回應狀態碼不一致" in d for d in diffs)


def test_ready_missing_503(contract: Doc, generated: Doc) -> None:
    del generated["paths"]["/ready"]["get"]["responses"]["503"]
    assert any("GET /ready：回應狀態碼不一致" in d for d in compare(contract, generated))


def test_implemented_path_missing_in_code(contract: Doc, generated: Doc) -> None:
    del generated["paths"]["/health"]
    assert any("GET /health" in d and "不存在" in d for d in compare(contract, generated))


def test_code_path_missing_in_contract(contract: Doc, generated: Doc) -> None:
    generated["paths"]["/api/v1/new"] = {"get": {"responses": {"200": {"description": "ok"}}}}
    assert any("GET /api/v1/new" in d and "合約沒有" in d for d in compare(contract, generated))


def test_planned_operations_are_skipped(contract: Doc, generated: Doc) -> None:
    # 所有端點都實作後合約裡不再有 planned，所以用一個合成的 planned 操作驗證「比對時略過」。
    planned_contract = copy.deepcopy(contract)
    planned_contract["paths"]["/future"] = {
        "get": {"x-status": "planned", "responses": {"200": {"description": "ok"}}}
    }
    assert compare(planned_contract, generated) == []


def test_missing_x_status_is_reported(contract: Doc, generated: Doc) -> None:
    broken = copy.deepcopy(contract)
    del broken["paths"]["/poses"]["get"]["x-status"]
    assert any("x-status" in d for d in compare(broken, generated))


def test_contract_defaults_to_bearer_auth(contract: Doc) -> None:
    assert contract["security"] == [{"bearerAuth": []}]
    assert contract["components"]["securitySchemes"]["bearerAuth"]["scheme"] == "bearer"


def test_public_endpoint_becomes_protected_in_code(contract: Doc, generated: Doc) -> None:
    generated["paths"]["/api/v1/meta"]["get"]["security"] = [{"bearerAuth": []}]
    diffs = compare(contract, generated)
    assert any("GET /api/v1/meta：授權要求不一致（合約 公開，程式 bearerAuth）" in d for d in diffs)


def test_contract_operation_without_security_inherits_default(
    contract: Doc, generated: Doc
) -> None:
    # 合約裡拿掉 security: [] 就變成沿用根層級的 bearerAuth，與程式的公開端點不一致。
    broken = copy.deepcopy(contract)
    del broken["paths"]["/meta"]["get"]["security"]
    diffs = compare(broken, generated)
    assert any("GET /api/v1/meta：授權要求不一致（合約 bearerAuth，程式 公開）" in d for d in diffs)


def test_rate_limit_response_missing_in_contract(contract: Doc, generated: Doc) -> None:
    broken = copy.deepcopy(contract)
    del broken["paths"]["/health"]["get"]["responses"]["429"]
    assert any("GET /health：回應狀態碼不一致" in d for d in compare(broken, generated))
