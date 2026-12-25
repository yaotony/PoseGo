from fastapi import FastAPI

from app.errors import register_exception_handlers
from app.logging_config import configure_logging
from app.middleware import RequestContextMiddleware
from app.routers import meta, operations
from app.settings import get_settings


def create_app() -> FastAPI:
    settings = get_settings()  # 缺少必填設定時在此啟動失敗
    configure_logging(settings.log_level)
    application = FastAPI(
        title=settings.app_name,
        version="0.1.0",
        description="PoseGo API — Phase 0 foundation",
    )
    register_exception_handlers(application)
    application.add_middleware(RequestContextMiddleware)
    application.include_router(operations.router)
    application.include_router(meta.router, prefix=settings.api_v1_prefix)
    return application


app = create_app()
