"""本機開發與測試用的 JWT 簽章金鑰與 token（取代真實 OIDC 提供者）。

金鑰只在本機產生，存在 backend/.dev-auth/（已被 .gitignore 排除），絕不放進 repo。
API 以 `OIDC_JWKS_URL=file://.../jwks.json` 讀公鑰；file:// 只在 APP_ENV=local 允許。

用法（在 backend/ 目錄）：
    uv run python -m scripts.dev_auth init               # 產生金鑰與 jwks.json
    uv run python -m scripts.dev_auth token --sub alice  # 簽 token（讀 OIDC_ISSUER、OIDC_AUDIENCE）

OIDC_ISSUER、OIDC_AUDIENCE 是逗號分隔清單時，token 取各自的第一個值（正規 issuer）。

tests/ 也用同一組函式在測試內動態產生金鑰。
"""

import argparse
import json
import os
import sys
import time
import uuid
from pathlib import Path
from typing import Any

import jwt
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from jwt.algorithms import RSAAlgorithm

BACKEND_DIR = Path(__file__).resolve().parents[1]
DEFAULT_DIR = BACKEND_DIR / ".dev-auth"
PRIVATE_KEY_FILE = "private_key.pem"
JWKS_FILE = "jwks.json"
ALGORITHM = "RS256"


def generate_rsa_key() -> rsa.RSAPrivateKey:
    return rsa.generate_private_key(public_exponent=65537, key_size=2048)


def public_jwk(private_key: rsa.RSAPrivateKey, kid: str) -> dict[str, Any]:
    jwk: dict[str, Any] = json.loads(RSAAlgorithm.to_jwk(private_key.public_key()))
    jwk.update({"kid": kid, "use": "sig", "alg": ALGORITHM})
    return jwk


def mint_token(
    private_key: rsa.RSAPrivateKey,
    *,
    kid: str,
    issuer: str,
    audience: str,
    subject: str,
    ttl_seconds: int = 3600,
    now: int | None = None,
    extra_claims: dict[str, Any] | None = None,
) -> str:
    issued_at = int(time.time()) if now is None else now
    claims: dict[str, Any] = {
        "iss": issuer,
        "aud": audience,
        "sub": subject,
        "iat": issued_at,
        "exp": issued_at + ttl_seconds,
    }
    claims.update(extra_claims or {})
    return jwt.encode(claims, private_key, algorithm=ALGORITHM, headers={"kid": kid})


def _init(directory: Path, force: bool) -> int:
    key_path = directory / PRIVATE_KEY_FILE
    if key_path.exists() and not force:
        print(f"{key_path} 已存在；要重新產生請加 --force。", file=sys.stderr)
        return 1
    directory.mkdir(parents=True, exist_ok=True)
    private_key = generate_rsa_key()
    kid = f"dev-{uuid.uuid4().hex[:8]}"
    key_path.write_bytes(
        private_key.private_bytes(
            serialization.Encoding.PEM,
            serialization.PrivateFormat.PKCS8,
            serialization.NoEncryption(),
        )
    )
    key_path.chmod(0o600)
    jwks = {"keys": [public_jwk(private_key, kid)]}
    (directory / JWKS_FILE).write_text(json.dumps(jwks, indent=2), encoding="utf-8")
    print(f"已產生本機開發用金鑰：{directory}")
    print(f"OIDC_JWKS_URL=file://{(directory / JWKS_FILE).resolve()}")
    return 0


def _first(value: str | None) -> str | None:
    """逗號分隔清單的第一個非空值（與 API 的正規 issuer 一致）。"""
    if not value:
        return None
    return next((part.strip() for part in value.split(",") if part.strip()), None)


def _token(directory: Path, subject: str, ttl_seconds: int) -> int:
    issuer = _first(os.environ.get("OIDC_ISSUER"))
    audience = _first(os.environ.get("OIDC_AUDIENCE"))
    if not issuer or not audience:
        print("請先設定 OIDC_ISSUER 與 OIDC_AUDIENCE（與 API 相同）。", file=sys.stderr)
        return 2
    key_path = directory / PRIVATE_KEY_FILE
    if not key_path.exists():
        print(f"找不到 {key_path}，請先執行 init。", file=sys.stderr)
        return 1
    private_key = serialization.load_pem_private_key(key_path.read_bytes(), password=None)
    if not isinstance(private_key, rsa.RSAPrivateKey):
        print("金鑰格式不是 RSA。", file=sys.stderr)
        return 1
    jwks = json.loads((directory / JWKS_FILE).read_text(encoding="utf-8"))
    kid = jwks["keys"][0]["kid"]
    print(
        mint_token(
            private_key,
            kid=kid,
            issuer=issuer,
            audience=audience,
            subject=subject,
            ttl_seconds=ttl_seconds,
        )
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="本機開發用 JWT 金鑰與 token")
    parser.add_argument("--dir", type=Path, default=DEFAULT_DIR, help="金鑰目錄")
    sub = parser.add_subparsers(dest="command", required=True)
    init = sub.add_parser("init", help="產生 RSA 金鑰與 jwks.json")
    init.add_argument("--force", action="store_true", help="覆寫既有金鑰")
    token = sub.add_parser("token", help="簽發 token")
    token.add_argument("--sub", required=True, help="token 的 sub（使用者在提供者的 ID）")
    token.add_argument("--ttl", type=int, default=3600, help="有效秒數")
    args = parser.parse_args(argv)
    if args.command == "init":
        return _init(args.dir, args.force)
    return _token(args.dir, args.sub, args.ttl)


if __name__ == "__main__":
    sys.exit(main())
