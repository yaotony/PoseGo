from fastapi import FastAPI
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "PoseGo API"
    app_env: str = "local"
    api_v1_prefix: str = "/api/v1"
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


settings = Settings()
app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="PoseGo API — Phase 0 foundation",
)


@app.get("/health", tags=["Operations"])
def health() -> dict[str, str]:
    return {"status": "ok", "service": "posego-api"}


@app.get("/ready", tags=["Operations"])
def ready() -> dict[str, str]:
    # Phase 0 TODO: verify PostgreSQL and Redis connectivity before returning ready.
    return {"status": "ready", "environment": settings.app_env}


@app.get(f"{settings.api_v1_prefix}/meta", tags=["Meta"])
def api_meta() -> dict[str, str]:
    return {"product": "PoseGo", "api_version": "v1"}
