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

    # Firebase
    FIREBASE_CREDENTIALS_JSON: str = ""

    # Google Cloud Vision
    GOOGLE_CLOUD_VISION_KEY: str = ""

    # AdMob (ad-unit IDs ship from here at runtime; app IDs live in the
    # mobile manifests). Leave empty in dev — the mobile AdsService falls
    # back to showing nothing when these are unset.
    ADS_ENABLED: bool = False
    ADMOB_ANDROID_BANNER_ID: str = ""
    ADMOB_ANDROID_REWARDED_ID: str = ""
    ADMOB_IOS_BANNER_ID: str = ""
    ADMOB_IOS_REWARDED_ID: str = ""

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
