"""
Background maintenance jobs.

After the Celery → QStash migration these are no longer Celery tasks.
Each job is a plain async function called by the
``/internal/tasks/<name>`` route when QStash delivers a payload.

Periodic execution comes from QStash Schedules — see
``scripts/register_qstash_schedules.py``.

⚠️ Serverless timing constraint
-------------------------------
Each QStash-invoked HTTP request runs inside Render's request budget.
Free-tier web services time out around 30 s; starter around 100 s. The
three jobs here currently run as **single-shot, all-users-at-once**
operations (they were written for the Celery-worker model that had no
hard time limit).

The full task inventory is in ``Docs/backend-deployment-review-2026-07-06.md``;
the three flagged jobs are:

* :func:`process_recurring_expenses`
* :func:`process_subscriptions`
* :func:`process_pending_notifications`

**Migration plan:** add ``batch_size`` + ``cursor`` parameters to the
underlying :class:`SchedulerService` methods and self-rescheduling via
QStash re-publish. Until that lands, these jobs are still safe on a
small user base (<~500 users / <30 s wall-clock per invocation). When
the base grows, see ``Docs/celery-migration-todo.md`` for the upgrade
recipe.
"""
from __future__ import annotations

import logging
from typing import Any, Dict

from app.services.scheduler_service import SchedulerService

logger = logging.getLogger(__name__)


async def process_recurring_expenses(_payload: Dict[str, Any]) -> Dict[str, Any]:
    """Run the daily recurring-expenses pass."""
    logger.info("process_recurring_expenses started")
    await SchedulerService.process_recurring_expenses()
    logger.info("process_recurring_expenses completed")
    return {"status": "ok"}


async def process_subscriptions(_payload: Dict[str, Any]) -> Dict[str, Any]:
    """Run the daily subscription-billing pass."""
    logger.info("process_subscriptions started")
    await SchedulerService.process_subscriptions()
    logger.info("process_subscriptions completed")
    return {"status": "ok"}


async def process_pending_notifications(_payload: Dict[str, Any]) -> Dict[str, Any]:
    """Run the every-15-minutes pending-notification drain."""
    logger.info("process_pending_notifications started")
    await SchedulerService.process_pending_notifications()
    logger.info("process_pending_notifications completed")
    return {"status": "ok"}