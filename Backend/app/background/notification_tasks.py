"""
Background notification dispatch.

After the Celery → QStash migration:

* :func:`dispatch_notification` — async coroutine called directly by
  ``/internal/tasks/dispatch_notification`` when QStash delivers a
  payload. Replaces the old Celery ``@celery_app.task`` function.

* :func:`enqueue_notification` — unified router-facing helper. Decides
  whether to use the durable QStash path (critical / no
  BackgroundTasks) or the in-process FastAPI path (fast UX nudges).

The ``schedule_notification`` legacy wrapper is preserved so old call
sites keep working.
"""
from __future__ import annotations

import logging
from typing import Any, Dict, Optional

from beanie import PydanticObjectId
from fastapi import BackgroundTasks

from app.models.user import User
from app.services.notification_service import NotificationService
from app.services.qstash_client import publish_task

logger = logging.getLogger(__name__)


# ── Direct task body (called by the internal route) ─────────────────────


async def dispatch_notification(
    user_id: str,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    is_critical: bool = False,
) -> str:
    """Send a single notification. Returns the notification id as a string.

    Pure async — no broker, no Celery context. Used both by the QStash
    internal route (durable) and by the in-process path (fast).
    """
    try:
        user = await User.get(PydanticObjectId(user_id))
    except Exception as exc:
        logger.exception(
            "dispatch_notification: failed to load user %s: %s", user_id, exc
        )
        raise

    if user is None:
        logger.error("dispatch_notification: user %s not found.", user_id)
        return ""

    notification = await NotificationService.dispatch(
        user=user,
        type=type,
        title=title,
        body=body,
        payload=payload or {},
        is_critical=is_critical,
    )
    return str(notification.id)


# ── FastAPI BackgroundTasks helper (non-critical fast path) ─────────────


async def _send_inline(
    user: User,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]],
    is_critical: bool,
) -> None:
    """Body of the FastAPI BackgroundTasks entry — never raises."""
    try:
        await NotificationService.dispatch(
            user=user,
            type=type,
            title=title,
            body=body,
            payload=payload,
            is_critical=is_critical,
        )
    except Exception:
        logger.exception(
            "Inline notification dispatch failed (user=%s, type=%s)",
            getattr(user, "id", None),
            type,
        )


# ── Unified router-facing helper ────────────────────────────────────────


async def enqueue_notification(
    user: User,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    is_critical: bool = False,
    background_tasks: Optional[BackgroundTasks] = None,
) -> None:
    """Pick the right dispatcher:

    * ``is_critical=True`` → durable QStash path (retried, survives restarts).
    * Non-critical with a ``background_tasks`` → FastAPI in-process (fast).
    * Non-critical without ``background_tasks`` → durable QStash fallback.

    Falls through to inline if QStash publish fails so a security alert
    is never silently dropped.
    """
    payload = payload or {}

    use_durable = is_critical or background_tasks is None

    if use_durable:
        try:
            await publish_task(
                "dispatch_notification",
                {
                    "user_id": str(user.id),
                    "type": type,
                    "title": title,
                    "body": body,
                    "payload": payload,
                    "is_critical": is_critical,
                },
            )
            return
        except Exception:
            logger.exception(
                "QStash publish failed for notification %r — falling back to inline.",
                type,
            )

    if background_tasks is not None:
        background_tasks.add_task(
            _send_inline,
            user,
            type,
            title,
            body,
            payload,
            is_critical,
        )
        return

    # Last-resort fire-and-forget inline call.
    logger.warning(
        "No dispatcher available for notification %r — running inline without tracking.",
        type,
    )
    import asyncio

    try:
        loop = asyncio.get_event_loop()
        if loop.is_running():
            asyncio.ensure_future(
                _send_inline(user, type, title, body, payload, is_critical)
            )
        else:
            loop.run_until_complete(
                _send_inline(user, type, title, body, payload, is_critical)
            )
    except RuntimeError:
        asyncio.run(
            _send_inline(user, type, title, body, payload, is_critical)
        )


# ── Backwards-compatible thin wrapper ───────────────────────────────────


def schedule_notification(
    background_tasks: BackgroundTasks,
    user: User,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    is_critical: bool = False,
) -> None:
    """Legacy sync shim. Always uses the FastAPI in-process path.

    New call sites should use :func:`enqueue_notification` (async) so
    critical alerts get the durable QStash path.
    """
    background_tasks.add_task(
        _send_inline,
        user,
        type,
        title,
        body,
        payload or {},
        is_critical,
    )