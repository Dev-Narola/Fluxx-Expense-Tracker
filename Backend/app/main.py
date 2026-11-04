"""
Flux Finance — FastAPI Backend
"""
from contextlib import asynccontextmanager
import json
import logging
import os
from typing import cast

import sentry_sdk
from beanie import init_beanie
from beanie.odm.utils.init import AsyncDatabase
from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from motor.motor_asyncio import AsyncIOMotorClient
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded

from app.core.config import settings
from app.core.limiter import limiter
from app.core.logging_config import configure_logging
from app.core.middleware import RequestIDMiddleware, SecurityHeadersMiddleware
from app.core.redis import close_redis, init_redis
from app.models import (
    User, Wallet, WalletTransaction, Expense, ExpenseCategory, HiddenCategory,
    Subscription, IncomeEntry, Contact, LedgerEntry,
)
from app.models.audit_log import AuditLog
from app.models.device_token import DeviceToken
from app.models.notification import Notification
from app.services.qstash_client import close_qstash


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Initialize structured logging
    configure_logging()
    logger = logging.getLogger("flux.main")
    
    if settings.SENTRY_DSN:
        sentry_sdk.init(
            dsn=settings.SENTRY_DSN,
            traces_sample_rate=1.0,
            profiles_sample_rate=1.0,
            environment=settings.SENTRY_ENVIRONMENT or settings.ENVIRONMENT
        )
        logger.info("Sentry initialized.")

    # Startup: Initialize Redis
    await init_redis()

    # Startup: Initialize Beanie
    # Added connection pooling configurations
    client = AsyncIOMotorClient(
        settings.MONGODB_URI,
        maxPoolSize=50,
        minPoolSize=10,
        serverSelectionTimeoutMS=5000,
    )
    app.state.mongodb_client = client
    database = cast(AsyncDatabase, client[settings.MONGODB_DB_NAME])
    await init_beanie(
        database=database,
        document_models=[
            User,
            Wallet,
            WalletTransaction,
            Expense,
            ExpenseCategory,
            HiddenCategory,
            Subscription,
            IncomeEntry,
            Contact,
            LedgerEntry,
            DeviceToken,
            Notification,
            AuditLog,
        ],
    )

    # Initialize Firebase Admin SDK
    import firebase_admin
    from firebase_admin import credentials
    
    firebase_creds_json = os.getenv("FIREBASE_CREDENTIALS_JSON")
    try:
        if firebase_creds_json:
            creds_dict = json.loads(firebase_creds_json)
            cred = credentials.Certificate(creds_dict)
            firebase_admin.initialize_app(cred)
            logger.info("Firebase Admin initialized successfully from env var.")
        else:
            # Fallback to local file for dev if it exists
            cred_path = "config/firebase-adminsdk.json"
            if os.path.exists(cred_path):
                cred = credentials.Certificate(cred_path)
                firebase_admin.initialize_app(cred)
                logger.info("Firebase Admin initialized successfully from local file.")
            else:
                logger.warning("Firebase Admin credentials not found. Push notifications disabled.")
    except Exception as e:
        logger.error(f"Failed to initialize Firebase Admin: {e}")

# Seed default categories
    from app.core.seeder import seed_default_categories
    await seed_default_categories()

    # Periodic jobs now run via QStash Schedules (see
    # scripts/register_qstash_schedules.py). The in-process scheduler is
    # kept only as an opt-in fallback for local development.
    if settings.ENABLE_WEB_SCHEDULER:
        from app.services.scheduler_service import SchedulerService

        SchedulerService.start()
    else:
        logger.info(
            "Web scheduler disabled; periodic jobs are handled by QStash schedules.",
        )

    yield

    # Shutdown: Close Redis (Upstash REST client)
    await close_redis()

    # Shutdown: Close QStash HTTP client
    await close_qstash()

    # Shutdown: Close DB
    if hasattr(app.state, "mongodb_client"):
        app.state.mongodb_client.close()
        logger.info("MongoDB client closed.")

    # Shutdown: Stop Scheduler (only if started)
    if settings.ENABLE_WEB_SCHEDULER:
        from app.services.scheduler_service import SchedulerService

        SchedulerService.stop()


def create_app() -> FastAPI:
    """Application factory."""
    app = FastAPI(
        title="Flux Finance API",
        description="Personal Finance OS — Backend API",
        version="1.0.0",
        docs_url="/docs" if settings.DEBUG else None,
        redoc_url="/redoc" if settings.DEBUG else None,
        lifespan=lifespan,
    )

    # Security Headers and Request ID Middleware
    app.add_middleware(SecurityHeadersMiddleware)
    app.add_middleware(RequestIDMiddleware)

    # CORS
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.ALLOWED_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # Rate Limiting
    app.state.limiter = limiter

    async def _handle_rate_limit(request: Request, exc: Exception) -> Response:
        return _rate_limit_exceeded_handler(request, exc)  # type: ignore[arg-type]

    app.add_exception_handler(RateLimitExceeded, _handle_rate_limit)

    main_logger = logging.getLogger("flux.main")

    async def global_exception_handler(request: Request, exc: Exception) -> Response:
        # Use lazy %-formatting so the message is only built when logging fires.
        main_logger.exception(
            "Unhandled Exception on %s %s", request.method, request.url
        )
        return JSONResponse(
            status_code=500,
            content={"detail": "An internal server error occurred."},
        )

    app.add_exception_handler(Exception, global_exception_handler)

    # Register routers
    _register_routers(app)

    return app


def _register_routers(app: FastAPI):
    from app.routers import auth, wallet, expenses, categories, subscriptions, income
    from app.routers import contacts, ledger, analytics, export, notifications, config
    from app.routers import health
    from app.routers import internal

    prefix = "/v1"

    # Health endpoint without v1 prefix
    app.include_router(health.router)

    # Internal task endpoints — guarded by QStash signature verification.
    # NOT prefixed with /v1 because QStash schedules are configured per URL.
    app.include_router(internal.router)

    app.include_router(auth.router, prefix=f"{prefix}/auth", tags=["Auth"])
    app.include_router(wallet.router, prefix=f"{prefix}/wallet", tags=["Wallet"])
    app.include_router(income.router, prefix=f"{prefix}/income", tags=["Income"])
    app.include_router(expenses.router, prefix=f"{prefix}/expenses", tags=["Expenses"])
    app.include_router(categories.router, prefix=f"{prefix}/categories", tags=["Categories"])
    app.include_router(subscriptions.router, prefix=f"{prefix}/subscriptions", tags=["Subscriptions"])
    app.include_router(contacts.router, prefix=f"{prefix}/contacts", tags=["Contacts"])
    app.include_router(ledger.router, prefix=f"{prefix}/ledger", tags=["Ledger"])
    app.include_router(analytics.router, prefix=f"{prefix}/analytics", tags=["Analytics"])
    app.include_router(export.router, prefix=f"{prefix}/export", tags=["Export"])
    app.include_router(notifications.router, prefix=f"{prefix}/notifications", tags=["Notifications"])
    app.include_router(config.router)


app = create_app()
