"""
Flux Finance — FastAPI Backend
"""
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings


def create_app() -> FastAPI:
    """Application factory."""
    app = FastAPI(
        title="Flux Finance API",
        description="Personal Finance OS — Backend API",
        version="1.0.0",
        docs_url="/docs" if settings.DEBUG else None,
        redoc_url="/redoc" if settings.DEBUG else None,
    )

    # CORS
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.ALLOWED_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # Register routers
    _register_routers(app)

    # Startup / shutdown
    @app.on_event("startup")
    async def on_startup():
        from app.core.database import init_db
        await init_db()

    return app


def _register_routers(app: FastAPI):
    from app.routers import auth, wallet, expenses, categories, subscriptions
    from app.routers import contacts, ledger, analytics, export, notifications

    prefix = "/v1"
    app.include_router(auth.router, prefix=f"{prefix}/auth", tags=["Auth"])
    app.include_router(wallet.router, prefix=f"{prefix}/wallet", tags=["Wallet"])
    app.include_router(expenses.router, prefix=f"{prefix}/expenses", tags=["Expenses"])
    app.include_router(categories.router, prefix=f"{prefix}/categories", tags=["Categories"])
    app.include_router(subscriptions.router, prefix=f"{prefix}/subscriptions", tags=["Subscriptions"])
    app.include_router(contacts.router, prefix=f"{prefix}/contacts", tags=["Contacts"])
    app.include_router(ledger.router, prefix=f"{prefix}/ledger", tags=["Ledger"])
    app.include_router(analytics.router, prefix=f"{prefix}/analytics", tags=["Analytics"])
    app.include_router(export.router, prefix=f"{prefix}/export", tags=["Export"])
    app.include_router(notifications.router, prefix=f"{prefix}/notifications", tags=["Notifications"])


app = create_app()
