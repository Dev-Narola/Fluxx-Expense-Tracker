"""Celery tasks for scheduled backend maintenance jobs."""
from __future__ import annotations

import asyncio
import logging
from typing import Awaitable, Callable

from app.celery_worker import celery_app, ensure_beanie_initialized
from app.services.scheduler_service import SchedulerService

logger = logging.getLogger(__name__)


def _run_job(job_name: str, job: Callable[[], Awaitable[None]]) -> str:
    """Run an async scheduler job inside a synchronous Celery task."""
    ensure_beanie_initialized()
    logger.info("Starting scheduled job: %s", job_name)
    asyncio.run(job())
    logger.info("Completed scheduled job: %s", job_name)
    return "ok"


@celery_app.task(name="app.background.maintenance_tasks.process_recurring_expenses")
def process_recurring_expenses() -> str:
    return _run_job(
        "process_recurring_expenses",
        SchedulerService.process_recurring_expenses,
    )


@celery_app.task(name="app.background.maintenance_tasks.process_subscriptions")
def process_subscriptions() -> str:
    return _run_job(
        "process_subscriptions",
        SchedulerService.process_subscriptions,
    )


@celery_app.task(name="app.background.maintenance_tasks.process_pending_notifications")
def process_pending_notifications() -> str:
    return _run_job(
        "process_pending_notifications",
        SchedulerService.process_pending_notifications,
    )
