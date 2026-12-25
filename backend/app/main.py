from fastapi import Depends, FastAPI

from app.auth import require_authentication
from app.errors import register_exception_handlers
from app.logging_config import configure_logging
from app.middleware import RequestContextMiddleware
from app.openapi_security import install_openapi_security
from app.routers import account, consents, favorites, meta, operations, sessions
from app.settings import get_settings


def create_app() -> FastAPI:
    settings = get_settings()  # 缺少必填設定時在此啟動失敗
    configure_logging(settings.log_level)
    application = FastAPI(
        title=settings.app_name,
        version="0.1.0",
        description="PoseGo API — Phase 0 foundation",
        # 預設拒絕：所有路由都要有效 token，只有 @public 標記的端點例外（app/auth.py）。
        dependencies=[Depends(require_authentication)],
    )
    register_exception_handlers(application)
    application.add_middleware(RequestContextMiddleware)
    application.include_router(operations.router)
    application.include_router(meta.router, prefix=settings.api_v1_prefix)
    application.include_router(favorites.router, prefix=settings.api_v1_prefix)
    application.include_router(sessions.router, prefix=settings.api_v1_prefix)
    application.include_router(consents.router, prefix=settings.api_v1_prefix)
    application.include_router(account.router, prefix=settings.api_v1_prefix)
    install_openapi_security(application)
    return application


app = create_app()
