"""
Application configuration from environment variables.
"""
from typing import List

from pydantic import model_validator
from pydantic_settings import BaseSettings

_DEFAULT_JWT_SECRET = "jwt-secret-change-me"


class Settings(BaseSettings):
    # App
    APP_NAME: str = "Flux Finance API"
    APP_VERSION: str = "1.0.0"
    DEBUG: bool = False  # Default to false for production safety
    ENVIRONMENT: str = "development"

    # MongoDB
    # Do NOT provide defaults for production secrets
    MONGODB_URI: str = ""
    MONGODB_DB_NAME: str = "flux_db"

    # Upstash Redis (REST) — OTP codes and the refresh-token blacklist.
    UPSTASH_REDIS_REST_URL: str = ""
    UPSTASH_REDIS_REST_TOKEN: str = ""

    # QStash — calls /internal/tasks/* on a schedule.
    QSTASH_TOKEN: str = ""
    QSTASH_CURRENT_SIGNING_KEY: str = ""
    QSTASH_NEXT_SIGNING_KEY: str = ""

    # Public URL of this service (used by QStash to call /internal/tasks/*).
    APP_URL: str = ""

    # JWT
    JWT_SECRET_KEY: str = _DEFAULT_JWT_SECRET
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 15
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30

    # OTP
    OTP_EXPIRE_MINUTES: int = 10

    # Cloudinary
    CLOUDINARY_CLOUD_NAME: str = ""
    CLOUDINARY_API_KEY: str = ""
    CLOUDINARY_API_SECRET: str = ""

    # Twilio
    TWILIO_ACCOUNT_SID: str = ""
    TWILIO_AUTH_TOKEN: str = ""
    TWILIO_PHONE_NUMBER: str = ""
    # Optional. A Messaging Service sends from an alphanumeric sender ID (needed for India's
    # DLT registration and many countries); set it and the phone number becomes a fallback.
    TWILIO_MESSAGING_SERVICE_SID: str = ""
    # Calling codes Flux may text from the server, e.g. "91,44,1". Empty means any. Numbers
    # elsewhere get "send it from your phone" instead (India: add 91 after DLT approval).
    SMS_COUNTRY_CODES: str = ""

    # Flux Pro (free plan allowances reset on the 1st of each month, UTC)
    FREE_SMS_PER_MONTH: int = 10
    FREE_SCANS_PER_MONTH: int = 10
    PLAY_PACKAGE_NAME: str = "com.flux.finance.flux"
    PRO_PRODUCT_IDS: str = "flux_pro"  # Play Console subscription id(s), comma separated
    # Service account with Play Console access; FIREBASE_CREDENTIALS_JSON is used when empty.
    GOOGLE_PLAY_CREDENTIALS_JSON: str = ""

    # Firebase
    FIREBASE_CREDENTIALS_JSON: str = ""

    # Google Cloud Vision
    GOOGLE_CLOUD_VISION_KEY: str = ""

    # Email
    SMTP_SERVER: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USERNAME: str = ""
    SMTP_PASSWORD: str = ""
    EMAIL_FROM: str = "Flux <noreply@flux.finance>"

    # OAuth
    GOOGLE_CLIENT_ID: str = ""

    # CORS
    # e.g., ["https://flux-finance.vercel.app"]
    ALLOWED_ORIGINS: List[str] = []

    @property
    def pro_product_ids(self) -> List[str]:
        return [p.strip() for p in self.PRO_PRODUCT_IDS.split(",") if p.strip()]

    @property
    def sms_country_codes(self) -> List[str]:
        return [c.strip().lstrip("+") for c in self.SMS_COUNTRY_CODES.split(",") if c.strip()]

    # Observability
    SENTRY_DSN: str = ""
    SENTRY_ENVIRONMENT: str = "development"

    # Rate Limiting
    RATE_LIMIT_GENERAL: str = "100/minute"
    RATE_LIMIT_AUTH: str = "10/minute"
    RATE_LIMIT_OTP: str = "5/minute"

    class Config:
        env_file = ".env"
        env_file_encoding = "utf-8"
        extra = "ignore"

    @model_validator(mode="after")
    def _refuse_default_secrets_in_production(self) -> "Settings":
        # Otherwise a missing env var means anyone can forge login tokens.
        if self.ENVIRONMENT == "production" and self.JWT_SECRET_KEY == _DEFAULT_JWT_SECRET:
            raise ValueError("JWT_SECRET_KEY must be set in production")
        return self


settings = Settings()
