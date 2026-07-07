"""Celery worker entry point for Flux Finance."""
from __future__ import annotations

import asyncio
import logging
from typing import Optional

from beanie import init_beanie
from beanie.odm.utils.init import AsyncDatabase
from celery import Celery
from celery.schedules import crontab
from celery.signals import worker_init, worker_process_init
from motor.motor_asyncio import AsyncIOMotorClient

from app.core.config import settings

logger = logging.getLogger(__name__)


celery_app = Celery(
    "flux_worker",
    broker=settings.CELERY_BROKER_URL,
    backend=settings.CELERY_RESULT_BACKEND,
    include=[
        "app.background.export_tasks",
        "app.background.notification_tasks",
        "app.background.maintenance_tasks",
    ],
)

celery_app.conf.update(
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    timezone="UTC",
    enable_utc=True,
    task_acks_late=True,
    worker_prefetch_multiplier=1,
    task_reject_on_worker_lost=True,
    broker_connection_retry_on_startup=True,
    result_expires=3600 * 6,
    task_default_queue="default",
    beat_schedule={
        "process-recurring-expenses-daily": {
            "task": "app.background.maintenance_tasks.process_recurring_expenses",
            "schedule": crontab(hour=0, minute=0),
        },
        "process-subscriptions-daily": {
            "task": "app.background.maintenance_tasks.process_subscriptions",
            "schedule": crontab(hour=9, minute=0),
        },
        "process-pending-notifications": {
            "task": "app.background.maintenance_tasks.process_pending_notifications",
            "schedule": crontab(minute="*/15"),
        },
    },
)


_initialised = False
_mongo_client: Optional[AsyncIOMotorClient] = None


async def _init_beanie_async() -> None:
    """Connect Motor and initialise Beanie. Safe to call more than once."""
    global _initialised, _mongo_client

    if _initialised:
        return

    if not settings.MONGODB_URI:
        raise RuntimeError("MONGODB_URI is not set; cannot start Celery worker.")

    _mongo_client = AsyncIOMotorClient(
        settings.MONGODB_URI,
        maxPoolSize=20,
        minPoolSize=2,
        serverSelectionTimeoutMS=10000,
    )
    database: AsyncDatabase = _mongo_client[settings.MONGODB_DB_NAME]

    from app.models import (  # noqa: WPS433 - late import avoids cycles
        Contact,
        Expense,
        ExpenseCategory,
        HiddenCategory,
        IncomeEntry,
        LedgerEntry,
        Subscription,
        User,
        Wallet,
        WalletTransaction,
    )
    from app.models.device_token import DeviceToken
    from app.models.notification import Notification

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
        ],
    )
    _initialised = True
    logger.info("Beanie initialised in Celery worker process.")


def _run_async(coro):
    """Run an async coroutine from a synchronous Celery process."""
    try:
        loop = asyncio.get_event_loop()
    except RuntimeError:
        loop = asyncio.new_event_loop()
        try:
            return loop.run_until_complete(coro)
        finally:
            loop.close()

    if loop.is_running():
        loop = asyncio.new_event_loop()
        try:
            return loop.run_until_complete(coro)
        finally:
            loop.close()

    return loop.run_until_complete(coro)


def ensure_beanie_initialized() -> None:
    """Synchronously ensure Beanie is ready before a task touches Mongo."""
    _run_async(_init_beanie_async())


@worker_init.connect
def _on_worker_init(**_kwargs) -> None:
    """Initialise Beanie in non-prefork workers and the parent process."""
    try:
        ensure_beanie_initialized()
    except Exception as exc:
        logger.exception("Failed to initialise Beanie in worker: %s", exc)
        raise


@worker_process_init.connect
def _on_worker_process_init(**_kwargs) -> None:
    """Re-initialise Beanie in each prefork child process."""
    global _initialised, _mongo_client
    _initialised = False
    _mongo_client = None
    try:
        ensure_beanie_initialized()
    except Exception as exc:
        logger.exception("Failed to initialise Beanie in worker child: %s", exc)
        raise
