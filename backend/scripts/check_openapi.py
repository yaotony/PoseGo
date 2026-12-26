"""比對 openapi/openapi.yaml 與 FastAPI 匯出的 schema。

規則（只比對合約中 `x-status: implemented` 的 path + method）：

1. 路徑與方法在程式中存在。
2. 回應狀態碼集合一致。
3. 各成功（2xx）回應的 JSON schema 必填欄位一致。
4. 授權要求（`security`）一致：公開端點是 `[]`，其他是 `bearerAuth`。
   合約的 operation 沒寫 `security` 時沿用根層級的預設（預設需要登入）。
5. 程式有、但合約沒有標成 implemented 的路徑也算差異。
6. `x-status: planned` 的操作略過。

用法（在 repo 根目錄）：
    uv run --project backend python backend/scripts/check_openapi.py
有差異時列出每一項並以 exit code 1 結束。
"""

import os
import sys
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

import yaml

BACKEND_DIR = Path(__file__).resolve().parents[1]
CONTRACT_PATH = BACKEND_DIR.parent / "openapi" / "openapi.yaml"
HTTP_METHODS = ("get", "put", "post", "delete", "options", "head", "patch", "trace")

Doc = dict[str, Any]
Operations = dict[tuple[str, str], Doc]


def resolve(doc: Doc, node: Any) -> Any:
    """展開本文件內的 `$ref`（僅支援 `#/...`）。"""
    seen: set[str] = set()
    while isinstance(node, dict) and "$ref" in node:
        ref = node["$ref"]
        if not ref.startswith("#/") or ref in seen:
            raise ValueError(f"無法解析 $ref：{ref}")
        seen.add(ref)
        target: Any = doc
        for part in ref[2:].split("/"):
            target = target[part.replace("~1", "/").replace("~0", "~")]
        node = target
    return node


def required_fields(doc: Doc, schema: Any) -> set[str]:
    """schema 的必填欄位（含 $ref 與 allOf 合併）。"""
    schema = resolve(doc, schema)
    if not isinstance(schema, dict):
        return set()
    fields = set(schema.get("required", []))
    for part in schema.get("allOf", []):
        fields |= required_fields(doc, part)
    return fields


def _server_prefix(servers: list[Doc]) -> str:
    return urlparse(servers[0]["url"]).path.rstrip("/") if servers else ""


def contract_operations(contract: Doc) -> tuple[Operations, list[str]]:
    """回傳 {(完整路徑, 方法): operation} 與合約本身的問題（例如缺少 x-status）。"""
    root_prefix = _server_prefix(contract.get("servers", []))
    ops: Operations = {}
    problems: list[str] = []
    for path, item in contract.get("paths", {}).items():
        prefix = _server_prefix(item["servers"]) if "servers" in item else root_prefix
        for method in HTTP_METHODS:
            if method not in item:
                continue
            op = item[method]
            if op.get("x-status") not in ("implemented", "planned"):
                problems.append(
                    f"合約 {method.upper()} {path}：x-status 必須是 implemented 或 planned"
                )
                continue
            ops[(prefix + path, method)] = op
    return ops, problems


def generated_operations(generated: Doc) -> Operations:
    return {
        (path, method): item[method]
        for path, item in generated.get("paths", {}).items()
        for method in HTTP_METHODS
        if method in item
    }


def _success_required(doc: Doc, op: Doc) -> dict[str, set[str] | None]:
    """{2xx 狀態碼: 必填欄位集合}；該回應沒有 JSON schema 時為 None。"""
    result: dict[str, set[str] | None] = {}
    for code, response in op.get("responses", {}).items():
        if not str(code).startswith("2"):
            continue
        response = resolve(doc, response)
        schema = response.get("content", {}).get("application/json", {}).get("schema")
        result[str(code)] = required_fields(doc, schema) if schema is not None else None
    return result


def _security(op: Doc, default: Any) -> frozenset[frozenset[str]]:
    """把 security requirement 正規化成「可滿足的 scheme 組合」集合；空集合代表公開。"""
    requirements = op.get("security", default) or []
    return frozenset(frozenset(req) for req in requirements if req)


def _describe_security(value: frozenset[frozenset[str]]) -> str:
    if not value:
        return "公開"
    return " 或 ".join(sorted("+".join(sorted(req)) for req in value))


def compare(contract: Doc, generated: Doc) -> list[str]:
    """回傳差異清單；空清單代表一致。"""
    contract_ops, diffs = contract_operations(contract)
    code_ops = generated_operations(generated)
    implemented = {k for k, op in contract_ops.items() if op["x-status"] == "implemented"}
    planned = {k for k, op in contract_ops.items() if op["x-status"] == "planned"}

    for key in sorted(implemented):
        label = f"{key[1].upper()} {key[0]}"
        if key not in code_ops:
            diffs.append(f"{label}：合約標示 implemented，但程式中不存在")
            continue
        c_op, g_op = contract_ops[key], code_ops[key]

        c_codes = {str(c) for c in c_op.get("responses", {})}
        g_codes = {str(c) for c in g_op.get("responses", {})}
        if c_codes != g_codes:
            diffs.append(
                f"{label}：回應狀態碼不一致（合約 {sorted(c_codes)}，程式 {sorted(g_codes)}）"
            )

        c_sec = _security(c_op, contract.get("security"))
        g_sec = _security(g_op, generated.get("security"))
        if c_sec != g_sec:
            diffs.append(
                f"{label}：授權要求不一致"
                f"（合約 {_describe_security(c_sec)}，程式 {_describe_security(g_sec)}）"
            )

        c_req = _success_required(contract, c_op)
        g_req = _success_required(generated, g_op)
        for code in sorted(c_req.keys() & g_req.keys()):
            if c_req[code] != g_req[code]:
                c_set, g_set = c_req[code], g_req[code]
                diffs.append(
                    f"{label} {code}：成功回應必填欄位不一致"
                    f"（合約 {sorted(c_set) if c_set is not None else '無 JSON schema'}，"
                    f"程式 {sorted(g_set) if g_set is not None else '無 JSON schema'}）"
                )

    for key in sorted(code_ops.keys() - implemented):
        label = f"{key[1].upper()} {key[0]}"
        if key in planned:
            diffs.append(f"{label}：程式已實作，但合約仍標示 planned，請改為 implemented")
        else:
            diffs.append(f"{label}：程式有此路徑，但合約沒有")
    return diffs


def load_contract(path: Path = CONTRACT_PATH) -> Doc:
    with path.open(encoding="utf-8") as f:
        loaded: Doc = yaml.safe_load(f)
    return loaded


def load_generated() -> Doc:
    # create_app() 只讀設定、不連資料庫或身分提供者；缺少時填入假值，讓本指令不依賴 .env。
    os.environ.setdefault("DATABASE_URL", "postgresql+psycopg://u:p@db.invalid:5432/x")
    os.environ.setdefault("REDIS_URL", "redis://cache.invalid:6379/0")
    os.environ.setdefault("OIDC_ISSUER", "https://issuer.invalid/")
    os.environ.setdefault("OIDC_AUDIENCE", "posego-api")
    os.environ.setdefault("OIDC_JWKS_URL", "https://issuer.invalid/jwks.json")
    if str(BACKEND_DIR) not in sys.path:
        sys.path.insert(0, str(BACKEND_DIR))
    from app.main import create_app

    schema: Doc = create_app().openapi()
    return schema


def run() -> list[str]:
    return compare(load_contract(), load_generated())


def main() -> int:
    diffs = run()
    if diffs:
        print(f"OpenAPI 合約與程式不一致（{len(diffs)} 項）：", file=sys.stderr)
        for d in diffs:
            print(f"  - {d}", file=sys.stderr)
        return 1
    print("OpenAPI 合約與程式一致。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
