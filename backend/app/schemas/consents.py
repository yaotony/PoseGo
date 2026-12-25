"""同意紀錄的請求與回應 schema（THREAT_MODEL §6）。"""

from datetime import datetime
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, StringConstraints

ConsentPurpose = Literal["cloud_photo_critique", "cloud_scene_analysis", "product_improvement"]
ConsentSource = Literal["ios", "android", "web"]

PolicyVersion = Annotated[
    str, StringConstraints(pattern=r"^[A-Za-z0-9][A-Za-z0-9._-]*$", max_length=40)
]
PolicyLocale = Annotated[
    str, StringConstraints(pattern=r"^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$", max_length=12)
]
Sha256Hex = Annotated[str, StringConstraints(pattern=r"^[0-9a-f]{64}$")]
AppVersion = Annotated[
    str, StringConstraints(pattern=r"^[A-Za-z0-9][A-Za-z0-9.+_-]*$", max_length=40)
]


class ConsentCreate(BaseModel):
    """一次同意（granted=true）或明確拒絕（granted=false）。

    撤回用 `/consents/{purpose}/withdraw`。
    """

    model_config = ConfigDict(extra="forbid")

    purpose: ConsentPurpose
    granted: bool
    policy_version: PolicyVersion
    policy_locale: PolicyLocale = Field(description="顯示給使用者的條款語系，例如 zh-TW。")
    policy_text_sha256: Sha256Hex = Field(
        description="顯示給使用者的條款全文 SHA-256（小寫十六進位）。"
    )
    source: ConsentSource
    app_version: AppVersion | None = None


class ConsentStatus(BaseModel):
    """某用途目前的狀態，以及最近一筆紀錄的版本與時間（都是伺服器時間）。"""

    purpose: ConsentPurpose
    granted: bool = Field(description="目前是否有有效同意（最近一筆同意且尚未撤回）。")
    policy_version: str | None
    recorded_at: datetime | None
    withdrawn_at: datetime | None


class ConsentStatusList(BaseModel):
    items: list[ConsentStatus]
