"""
Flux Finance — FastAPI Backend
"""
from typing import cast

from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from app.core.limiter import limiter
from contextlib import asynccontextmanager
from motor.motor_asyncio import AsyncIOMotorClient
from beanie import init_beanie
from beanie.odm.utils.init import AsyncDatabase

from app.core.config import settings
from app.core.redis import init_redis, close_redis
from app.services.scheduler_service import SchedulerService
from app.models import (
    User, Wallet, WalletTransaction, Expense, ExpenseCategory, HiddenCategory,
    Subscription, IncomeEntry, Contact, LedgerEntry
)

# Limiter is imported above from core


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Startup: Initialize Redis
    await init_redis()

    # Startup: Initialize Scheduler
    SchedulerService.start()

    # Startup: Initialize Beanie
    client = AsyncIOMotorClient(settings.MONGODB_URI)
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
        ],
    )

    # Seed default categories
    from app.core.seeder import seed_default_categories
    await seed_default_categories()

    yield

    # Shutdown: Close Redis
    await close_redis()

    # Shutdown: Stop Scheduler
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

    # Register routers
    _register_routers(app)

    return app


def _register_routers(app: FastAPI):
    from app.routers import auth, wallet, expenses, categories, subscriptions, income
    from app.routers import contacts, ledger, analytics, export, notifications

    prefix = "/v1"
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


app = create_app()
