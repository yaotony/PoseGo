from typing import Annotated

from fastapi import APIRouter, Depends

from app.checks import DependencyChecks, get_dependency_checks
from app.errors import ServiceUnavailableError
from app.settings import Settings, get_settings

router = APIRouter(tags=["Operations"])


@router.get("/health")
def health() -> dict[str, str]:
    """存活檢查：不碰任何外部依賴，永遠回 200。"""
    return {"status": "ok", "service": "posego-api"}


@router.get("/ready")
def ready(
    settings: Annotated[Settings, Depends(get_settings)],
    checks: Annotated[DependencyChecks, Depends(get_dependency_checks)],
) -> dict[str, str]:
    """就緒檢查：PostgreSQL `SELECT 1` 與 Redis ping，任一失敗回 503。"""
    try:
        checks.database(settings)
    except Exception:
        raise ServiceUnavailableError("not_ready", "PostgreSQL 無法連線或查詢失敗。") from None
    try:
        checks.redis(settings)
    except Exception:
        raise ServiceUnavailableError("not_ready", "Redis 無法連線或 ping 失敗。") from None
    return {"status": "ready", "environment": settings.app_env}
