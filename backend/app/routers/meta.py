from fastapi import APIRouter
from pydantic import BaseModel

from app.auth import public

router = APIRouter(tags=["Meta"])


class MetaResponse(BaseModel):
    product: str
    api_version: str


@router.get("/meta")
@public
def api_meta() -> MetaResponse:
    return MetaResponse(product="PoseGo", api_version="v1")
