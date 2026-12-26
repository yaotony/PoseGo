"""應用程式設定：由環境變數（或 .env）讀取，啟動時驗證。"""

from functools import lru_cache
from typing import Self

from pydantic import ValidationError, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

# 只接受非對稱簽章；HS*（共用密鑰）與 none 一律拒絕，避免演算法混淆攻擊。
ALLOWED_JWT_ALGORITHMS = frozenset(
    {"RS256", "RS384", "RS512", "PS256", "PS384", "PS512", "ES256", "ES384", "ES512"}
)


class Settings(BaseSettings):
    app_name: str = "PoseGo API"
    app_env: str = "local"
    api_v1_prefix: str = "/api/v1"
    log_level: str = "INFO"
    database_url: str
    redis_url: str
    dependency_timeout_seconds: float = 2.0

    # --- OIDC／JWT（見 app/auth.py）---
    oidc_issuer: str
    oidc_audience: str
    oidc_jwks_url: str
    # 逗號分隔，例如 "RS256" 或 "RS256,ES256"。
    oidc_algorithms: str = "RS256"
    oidc_leeway_seconds: int = 30
    oidc_jwks_cache_seconds: int = 300

    # --- 速率限制（見 app/rate_limit.py）---
    rate_limit_enabled: bool = True
    rate_limit_window_seconds: int = 60
    # 每個來源 IP 每個時間窗的請求數（行動網路 CGNAT 會讓多人共用 IP，所以比每使用者寬鬆）。
    rate_limit_ip_requests: int = 300
    # 每個登入使用者每個時間窗的請求數。
    rate_limit_user_requests: int = 120
    # Redis 失敗後，這段時間內不再嘗試連線（一般端點放行、敏感端點回 503）。
    rate_limit_redis_retry_seconds: float = 5.0

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @field_validator("oidc_algorithms")
    @classmethod
    def _check_algorithms(cls, value: str) -> str:
        algorithms = [a.strip() for a in value.split(",") if a.strip()]
        if not algorithms:
            raise ValueError("至少要指定一種演算法")
        unsupported = sorted(set(algorithms) - ALLOWED_JWT_ALGORITHMS)
        if unsupported:
            raise ValueError(f"不允許的演算法 {unsupported}（只接受 RS*、PS*、ES*）")
        return ",".join(algorithms)

    @field_validator("oidc_leeway_seconds")
    @classmethod
    def _check_leeway(cls, value: int) -> int:
        if not 0 <= value <= 300:
            raise ValueError("必須介於 0 到 300 秒")
        return value

    @field_validator(
        "rate_limit_window_seconds", "rate_limit_ip_requests", "rate_limit_user_requests"
    )
    @classmethod
    def _check_positive(cls, value: int) -> int:
        if value < 1:
            raise ValueError("必須是正整數")
        return value

    @field_validator("rate_limit_redis_retry_seconds")
    @classmethod
    def _check_retry(cls, value: float) -> float:
        if not 0 <= value <= 300:
            raise ValueError("必須介於 0 到 300 秒")
        return value

    @model_validator(mode="after")
    def _check_jwks_url(self) -> Self:
        # file:// 與 http:// 只供本機開發（scripts/dev_auth.py 產生的測試金鑰）。
        if self.app_env != "local" and not self.oidc_jwks_url.startswith("https://"):
            raise ValueError("APP_ENV 不是 local 時，OIDC_JWKS_URL 必須是 https://")
        return self

    @property
    def jwt_algorithms(self) -> list[str]:
        return self.oidc_algorithms.split(",")

    @property
    def psycopg_dsn(self) -> str:
        """SQLAlchemy 風格的 `postgresql+psycopg://` 轉成 psycopg 可用的 `postgresql://`。"""
        return self.database_url.replace("postgresql+psycopg://", "postgresql://", 1)


class SettingsError(RuntimeError):
    """必填設定缺少或格式錯誤，啟動即失敗。"""


@lru_cache
def get_settings() -> Settings:
    try:
        return Settings()  # type: ignore[call-arg]
    except ValidationError as exc:
        problems = "; ".join(
            f"{'.'.join(str(p) for p in e['loc']).upper()}: {e['msg']}" for e in exc.errors()
        )
        raise SettingsError(
            f"設定不完整，無法啟動（{problems}）。"
            "請設定環境變數 DATABASE_URL、REDIS_URL 與 OIDC_ISSUER、OIDC_AUDIENCE、"
            "OIDC_JWKS_URL，可參考 .env.example。"
        ) from None
