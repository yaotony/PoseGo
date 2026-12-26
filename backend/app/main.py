from fastapi import Depends, FastAPI

from app.auth import require_authentication
from app.errors import register_exception_handlers
from app.logging_config import configure_logging
from app.middleware import RequestContextMiddleware
from app.openapi_security import install_openapi_security
from app.rate_limit import limit_by_ip, limit_by_user
from app.routers import (
    account,
    consents,
    favorites,
    meta,
    operations,
    poses,
    recommendations,
    sessions,
    subscriptions,
)
from app.settings import get_settings


def create_app() -> FastAPI:
    settings = get_settings()  # 缺少必填設定時在此啟動失敗
    configure_logging(settings.log_level)
    application = FastAPI(
        title=settings.app_name,
        version="0.1.0",
        description="PoseGo API — Phase 0 foundation",
        # 依序執行：每 IP 速率限制 → 預設拒絕（只有 @public 端點不需 token，app/auth.py）
        # → 每使用者速率限制（app/rate_limit.py）。
        dependencies=[
            Depends(limit_by_ip),
            Depends(require_authentication),
            Depends(limit_by_user),
        ],
    )
    register_exception_handlers(application)
    application.add_middleware(RequestContextMiddleware)
    application.include_router(operations.router)
    application.include_router(meta.router, prefix=settings.api_v1_prefix)
    application.include_router(favorites.router, prefix=settings.api_v1_prefix)
    application.include_router(sessions.router, prefix=settings.api_v1_prefix)
    application.include_router(poses.router, prefix=settings.api_v1_prefix)
    application.include_router(recommendations.router, prefix=settings.api_v1_prefix)
    application.include_router(consents.router, prefix=settings.api_v1_prefix)
    application.include_router(account.router, prefix=settings.api_v1_prefix)
    application.include_router(subscriptions.router, prefix=settings.api_v1_prefix)
    install_openapi_security(application)
    return application


app = create_app()
