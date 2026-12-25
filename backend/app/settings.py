"""應用程式設定：由環境變數（或 .env）讀取，啟動時驗證。"""

from functools import lru_cache

from pydantic import ValidationError
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "PoseGo API"
    app_env: str = "local"
    api_v1_prefix: str = "/api/v1"
    log_level: str = "INFO"
    database_url: str
    redis_url: str
    dependency_timeout_seconds: float = 2.0

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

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
            "請設定環境變數 DATABASE_URL 與 REDIS_URL，可參考 .env.example。"
        ) from None
