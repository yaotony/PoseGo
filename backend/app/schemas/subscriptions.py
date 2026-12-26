"""會員訂閱的請求與回應 schema（#96）。"""

from datetime import datetime
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, StringConstraints


class SubscriptionVerifyRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    platform: Literal["apple", "google"]
    product_id: Annotated[str, StringConstraints(pattern=r"^[A-Za-z0-9._]{1,150}$")]
    # Apple：StoreKit 2 交易的 JWS；Google：購買 token。只用來驗證，不存、不記 log。
    receipt_or_token: Annotated[str, StringConstraints(min_length=1, max_length=16384)]


class MembershipStatusOut(BaseModel):
    active: bool
    plan: Literal["yearly", "monthly"] | None
    expires_at: datetime | None
    platform: Literal["apple", "google"] | None
    status: Literal["active", "grace", "expired", "revoked"] | None
