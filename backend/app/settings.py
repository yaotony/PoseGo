"""應用程式設定：由環境變數（或 .env）讀取，啟動時驗證。"""

from dataclasses import dataclass
from functools import lru_cache
from typing import Literal, Self

from pydantic import SecretStr, ValidationError, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

# 只接受非對稱簽章；HS*（共用密鑰）與 none 一律拒絕，避免演算法混淆攻擊。
ALLOWED_JWT_ALGORITHMS = frozenset(
    {"RS256", "RS384", "RS512", "PS256", "PS384", "PS512", "ES256", "ES384", "ES512"}
)


# 只供 APP_ENV=local 使用的同意紀錄假名化金鑰（不是秘密）；其他環境必須設定 CONSENT_SUBJECT_KEY。
LOCAL_DEV_CONSENT_SUBJECT_KEY = "posego-local-dev-only-consent-subject-key"
_MIN_CONSENT_SUBJECT_KEY_LENGTH = 32

APPLE_ISSUER = "https://appleid.apple.com"
APPLE_JWKS_URL = "https://appleid.apple.com/auth/keys"


def split_csv(value: str) -> tuple[str, ...]:
    """逗號分隔字串轉成去空白、去空值的 tuple（保留順序）。"""
    return tuple(part.strip() for part in value.split(",") if part.strip())


@dataclass(frozen=True)
class OidcProvider:
    """一個 OIDC 身分提供者的驗證設定（見 app/auth.py 的 MultiIssuerVerifier）。"""

    name: str  # "primary" | "apple"，只供 log／除錯
    issuers: tuple[str, ...]  # issuers[0] 是正規 issuer，寫入 users.auth_issuer
    audiences: tuple[str, ...]
    jwks_url: str


class Settings(BaseSettings):
    app_name: str = "PoseGo API"
    app_env: str = "local"
    api_v1_prefix: str = "/api/v1"
    log_level: str = "INFO"
    database_url: str
    redis_url: str
    dependency_timeout_seconds: float = 2.0

    # --- OIDC／JWT（見 app/auth.py）---
    # 主要提供者（正式環境是 Google，本機是 scripts/dev_auth.py 的開發金鑰）。
    # issuer 與 audience 都可用逗號分隔多個值；issuer 的第一個值是正規 issuer，
    # 例如 Google 填 "https://accounts.google.com,accounts.google.com"。
    oidc_issuer: str
    oidc_audience: str
    oidc_jwks_url: str
    # Apple（Sign in with Apple）：填 bundle id（可逗號分隔多個）才啟用；沒設或空字串表示不啟用。
    oidc_apple_audience: str | None = None
    oidc_apple_issuer: str = APPLE_ISSUER
    oidc_apple_jwks_url: str = APPLE_JWKS_URL
    # JWKS 遇到未知 kid 時，兩次強制重抓之間至少間隔的秒數（防止以亂編 kid 狂打提供者）。
    oidc_jwks_refresh_cooldown_seconds: int = 60
    # 逗號分隔，例如 "RS256" 或 "RS256,ES256"。
    oidc_algorithms: str = "RS256"
    oidc_leeway_seconds: int = 30
    oidc_jwks_cache_seconds: int = 300

    # --- 速率限制（見 app/rate_limit.py）---
    rate_limit_enabled: bool = True
    rate_limit_window_seconds: int = 60
    # 每個來源 IP 每個時間窗的請求數（行動網路 CGNAT 會讓多人共用 IP，所以比每使用者寬鬆）。
    rate_limit_ip_requests: int = 300
    # 每個登入使用者每個時間窗的請求數。
    rate_limit_user_requests: int = 120
    # Redis 失敗後，這段時間內不再嘗試連線（一般端點放行、敏感端點回 503）。
    rate_limit_redis_retry_seconds: float = 5.0
    # --- 同意紀錄與資料保存（app/consents.py、app/retention.py）---
    # 計算 consent_records.subject_ref（HMAC-SHA256）的伺服器金鑰；帳號刪除後仍能以 OIDC sub
    # 查回「某人是否曾同意」，但看不出是誰。APP_ENV 不是 local 時必填，至少 32 字元。
    consent_subject_key: SecretStr | None = None
    # 拍攝 session 的保存天數（暫定 365，待 owner 決定）；`python -m app.retention` 清除超過的。
    data_retention_days: int = 365

    # --- 會員訂閱收據驗證（app/receipts/，#96）；全部選填，不擋啟動 ---
    # 逗號分隔的商店 product id；Apple 與 Google 的 id 可以不同，兩邊都列進來。
    iap_yearly_product_ids: str = ""
    iap_monthly_product_ids: str = ""
    # App Store Server API 金鑰（App Store Connect → 使用者與存取 → 整合 → App 內購買項目）。
    apple_iap_issuer_id: str | None = None
    apple_iap_key_id: str | None = None
    # .p8 的 PEM 內容；放在單行環境變數時換行可寫成 \n。
    apple_iap_private_key: SecretStr | None = None
    apple_bundle_id: str | None = None
    # App Store 上的 App Apple ID（數字）；正式環境的 SignedDataVerifier 必填。
    apple_app_apple_id: int | None = None
    # 接受 sandbox 收據（App 審核走 sandbox）；收據的環境會記錄在 subscriptions.environment。
    apple_iap_allow_sandbox: bool = True
    google_play_package_name: str | None = None
    # Play Console 服務帳號 JSON 金鑰的檔案路徑（不放內容）。
    google_play_service_account_file: str | None = None
    iap_http_timeout_seconds: float = 10.0

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @field_validator("data_retention_days")
    @classmethod
    def _check_retention(cls, value: int) -> int:
        if not 1 <= value <= 3650:
            raise ValueError("必須介於 1 到 3650 天")
        return value

    @field_validator("oidc_algorithms")
    @classmethod
    def _check_algorithms(cls, value: str) -> str:
        algorithms = [a.strip() for a in value.split(",") if a.strip()]
        if not algorithms:
            raise ValueError("至少要指定一種演算法")
        unsupported = sorted(set(algorithms) - ALLOWED_JWT_ALGORITHMS)
        if unsupported:
            raise ValueError(f"不允許的演算法 {unsupported}（只接受 RS*、PS*、ES*）")
        return ",".join(algorithms)

    @field_validator("oidc_issuer", "oidc_audience", "oidc_apple_issuer")
    @classmethod
    def _check_csv_list(cls, value: str) -> str:
        items = split_csv(value)
        if not items:
            raise ValueError("至少要指定一個值")
        return ",".join(items)

    @field_validator("oidc_apple_audience")
    @classmethod
    def _normalize_apple_audience(cls, value: str | None) -> str | None:
        if value is None:
            return None
        items = split_csv(value)
        return ",".join(items) if items else None

    @field_validator("oidc_jwks_refresh_cooldown_seconds")
    @classmethod
    def _check_refresh_cooldown(cls, value: int) -> int:
        if not 0 <= value <= 3600:
            raise ValueError("必須介於 0 到 3600 秒")
        return value

    @field_validator("oidc_leeway_seconds")
    @classmethod
    def _check_leeway(cls, value: int) -> int:
        if not 0 <= value <= 300:
            raise ValueError("必須介於 0 到 300 秒")
        return value

    @field_validator(
        "rate_limit_window_seconds", "rate_limit_ip_requests", "rate_limit_user_requests"
    )
    @classmethod
    def _check_positive(cls, value: int) -> int:
        if value < 1:
            raise ValueError("必須是正整數")
        return value

    @field_validator("rate_limit_redis_retry_seconds")
    @classmethod
    def _check_retry(cls, value: float) -> float:
        if not 0 <= value <= 300:
            raise ValueError("必須介於 0 到 300 秒")
        return value

    @model_validator(mode="after")
    def _check_jwks_url(self) -> Self:
        # file:// 與 http:// 只供本機開發（scripts/dev_auth.py 產生的測試金鑰）。
        if self.app_env != "local":
            for provider in self.oidc_providers:
                if not provider.jwks_url.startswith("https://"):
                    name = "OIDC_JWKS_URL" if provider.name == "primary" else "OIDC_APPLE_JWKS_URL"
                    raise ValueError(f"APP_ENV 不是 local 時，{name} 必須是 https://")
        return self

    @model_validator(mode="after")
    def _check_issuers_disjoint(self) -> Self:
        # 驗證時依 token 的 iss 選提供者，同一個 iss 不能對到兩個提供者。
        seen: set[str] = set()
        for provider in self.oidc_providers:
            overlap = seen.intersection(provider.issuers)
            if overlap:
                raise ValueError(f"OIDC 提供者的 issuer 重疊：{sorted(overlap)}")
            seen.update(provider.issuers)
        return self

    @model_validator(mode="after")
    def _check_consent_subject_key(self) -> Self:
        key = self.consent_subject_key
        if key is not None and len(key.get_secret_value()) < _MIN_CONSENT_SUBJECT_KEY_LENGTH:
            raise ValueError(f"CONSENT_SUBJECT_KEY 至少要 {_MIN_CONSENT_SUBJECT_KEY_LENGTH} 字元")
        if key is None and self.app_env != "local":
            raise ValueError("APP_ENV 不是 local 時必須設定 CONSENT_SUBJECT_KEY")
        return self

    @property
    def consent_subject_secret(self) -> bytes:
        """subject_ref 的 HMAC 金鑰；local 未設定時用固定的開發值。"""
        key = self.consent_subject_key
        value = key.get_secret_value() if key is not None else LOCAL_DEV_CONSENT_SUBJECT_KEY
        return value.encode()

    @staticmethod
    def _id_set(value: str) -> frozenset[str]:
        return frozenset(v.strip() for v in value.split(",") if v.strip())

    def plan_for_product(self, product_id: str) -> Literal["yearly", "monthly"] | None:
        """商店 product id 對應的方案；不認得時回 None。"""
        if product_id in self._id_set(self.iap_yearly_product_ids):
            return "yearly"
        if product_id in self._id_set(self.iap_monthly_product_ids):
            return "monthly"
        return None

    @property
    def apple_iap_configured(self) -> bool:
        return bool(
            self.apple_iap_issuer_id
            and self.apple_iap_key_id
            and self.apple_iap_private_key is not None
            and self.apple_iap_private_key.get_secret_value()
            and self.apple_bundle_id
            and self.apple_app_apple_id is not None
        )

    @property
    def google_iap_configured(self) -> bool:
        return bool(self.google_play_package_name and self.google_play_service_account_file)

    @property
    def oidc_providers(self) -> list[OidcProvider]:
        """要接受的 OIDC 提供者：主要提供者，加上有設定 OIDC_APPLE_AUDIENCE 時的 Apple。"""
        providers = [
            OidcProvider(
                name="primary",
                issuers=split_csv(self.oidc_issuer),
                audiences=split_csv(self.oidc_audience),
                jwks_url=self.oidc_jwks_url,
            )
        ]
        if self.oidc_apple_audience:
            providers.append(
                OidcProvider(
                    name="apple",
                    issuers=split_csv(self.oidc_apple_issuer),
                    audiences=split_csv(self.oidc_apple_audience),
                    jwks_url=self.oidc_apple_jwks_url,
                )
            )
        return providers

    @property
    def jwt_algorithms(self) -> list[str]:
        return self.oidc_algorithms.split(",")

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
            "請設定環境變數 DATABASE_URL、REDIS_URL 與 OIDC_ISSUER、OIDC_AUDIENCE、"
            "OIDC_JWKS_URL，可參考 .env.example。"
        ) from None
