"""
Application configuration from environment variables.
"""
from pydantic_settings import BaseSettings
from typing import List


class Settings(BaseSettings):
    # App
    APP_NAME: str = "Flux Finance API"
    APP_VERSION: str = "1.0.0"
    DEBUG: bool = False  # Default to false for production safety
    ENVIRONMENT: str = "development"
    SECRET_KEY: str = "change-me-in-production"

    # MongoDB
    # Do NOT provide defaults for production secrets
    MONGODB_URI: str = ""
    MONGODB_DB_NAME: str = "flux_db"

# Upstash Redis (REST) — for OTP + token blacklist. Not a Celery broker anymore.
    UPSTASH_REDIS_REST_URL: str = ""
    UPSTASH_REDIS_REST_TOKEN: str = ""
    # Legacy alias — old env files still on developer laptops.
    REDIS_URL: str = "redis://localhost:6379/0"

    # QStash — replaces Celery for all background-task dispatch & scheduling.
    QSTASH_TOKEN: str = ""
    QSTASH_CURRENT_SIGNING_KEY: str = ""
    QSTASH_NEXT_SIGNING_KEY: str = ""

    # Public URL of this service (used by QStash to call /internal/tasks/*).
    APP_URL: str = ""

    # Maintenance-job batching — kept as a knob for when user counts grow.
    MAINTENANCE_BATCH_SIZE: int = 100

    # In-process scheduler fallback (local dev only).
    ENABLE_WEB_SCHEDULER: bool = False
    # Legacy flags preserved so old env files keep working.
    EXPORT_USE_CELERY: bool = True
    CELERY_BROKER_URL: str = "redis://localhost:6379/1"
    CELERY_RESULT_BACKEND: str = "redis://localhost:6379/1"

    # JWT
    JWT_SECRET_KEY: str = "jwt-secret-change-me"
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 15
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30

    # Bcrypt
    BCRYPT_SALT_ROUNDS: int = 12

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
    FIREBASE_CREDENTIALS_PATH: str = ""
    FIREBASE_CREDENTIALS_JSON: str = ""

    # Google Cloud Vision
    GOOGLE_CLOUD_VISION_KEY: str = ""

    # AdMob (ad-unit IDs ship from here at runtime; app IDs live in the
    # mobile manifests). Leave empty in dev — the mobile AdsService falls
    # back to showing nothing when these are unset.
    ADS_ENABLED: bool = False
    ADMOB_ANDROID_APP_ID: str = ""
    ADMOB_IOS_APP_ID: str = ""
    ADMOB_ANDROID_BANNER_ID: str = ""
    ADMOB_ANDROID_INTERSTITIAL_ID: str = ""
    ADMOB_ANDROID_REWARDED_ID: str = ""
    ADMOB_IOS_BANNER_ID: str = ""
    ADMOB_IOS_INTERSTITIAL_ID: str = ""
    ADMOB_IOS_REWARDED_ID: str = ""

    # Email
    SMTP_SERVER: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USERNAME: str = ""
    SMTP_PASSWORD: str = ""
    EMAIL_FROM: str = "Flux <noreply@flux.finance>"

    # OAuth
    GOOGLE_CLIENT_ID: str = ""
    GOOGLE_CLIENT_SECRET: str = ""
    APPLE_CLIENT_ID: str = ""
    APPLE_CLIENT_SECRET: str = ""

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


settings = Settings()
