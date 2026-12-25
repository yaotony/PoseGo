from fastapi import APIRouter

router = APIRouter(tags=["Meta"])


@router.get("/meta")
def api_meta() -> dict[str, str]:
    return {"product": "PoseGo", "api_version": "v1"}
