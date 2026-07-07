"""
Background notification dispatch.

Two paths are exposed so callers can pick the durability trade-off:

* ``schedule_notification(background_tasks, user, ...)`` — fast, in-process
  dispatch via FastAPI ``BackgroundTasks``. Lost if the web worker restarts
  mid-flight; fine for low-stakes UX nudges.

* ``dispatch_notification.apply_async(...)`` — durable Celery dispatch. Retried
  across worker restarts; visible in Flower; survives process death. Use this
  for *security-critical* alerts.

Use the unified ``enqueue_notification(user, type, title, body, payload,
is_critical=False, background_tasks=None)`` from routers — it routes
automatically: critical → Celery, everything else → FastAPI BackgroundTasks
(if one is supplied). If no ``background_tasks`` is supplied, falls through
to direct Celery for everything.
"""
from __future__ import annotations

import logging
from typing import Any, Dict, Optional

from beanie import PydanticObjectId
from celery import shared_task
from fastapi import BackgroundTasks

from app.celery_worker import celery_app
from app.models.user import User
from app.services.notification_service import NotificationService

logger = logging.getLogger(__name__)


# ── Celery entry point ─────────────────────────────────────────────────


@celery_app.task(  # type: ignore[misc]
    name="app.background.notification_tasks.dispatch_notification",
    bind=True,
    autoretry_for=(ConnectionError, TimeoutError),
    retry_backoff=True,
    retry_backoff_max=180,
    retry_jitter=True,
    max_retries=3,
    acks_late=True,
)
def dispatch_notification(
    self,  # noqa: D401 - bound celery task
    user_id: str,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    is_critical: bool = False,
) -> str:
    """
    Durably dispatch a notification through Celery.

    Always serialises arguments as JSON (see Celery ``task_serializer`` in
    ``app.celery_worker``), so ``payload`` dicts cross the wire cleanly.

    Returns the notification ID as a string on success.
    """
    import asyncio

    from app.celery_worker import ensure_beanie_initialized

    ensure_beanie_initialized()

    async def _dispatch() -> str:
        try:
            user = await User.get(PydanticObjectId(user_id))
        except Exception as exc:
            logger.exception(
                "Celery dispatch: failed to load user %s: %s", user_id, exc
            )
            raise

        if user is None:
            logger.error("Celery dispatch: user %s not found.", user_id)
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

    return asyncio.run(_dispatch())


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
        # Notification dispatch errors must never escape into the request lifecycle.
        logger.exception(
            "Inline notification dispatch failed (user=%s, type=%s)",
            getattr(user, "id", None),
            type,
        )


# ── Unified router-facing helper ────────────────────────────────────────


def enqueue_notification(
    user: User,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    is_critical: bool = False,
    background_tasks: Optional[BackgroundTasks] = None,
) -> None:
    """
    Pick the right queue:

    * ``is_critical=True`` → always Celery (durable, retried).
    * Non-critical with a ``background_tasks`` → FastAPI in-process (fast).
    * Non-critical without ``background_tasks`` → Celery fallback (used by
      worker-context callers — keeps the dispatch observable and retryable).
    """
    payload = payload or {}

    # Decide whether Celery is the primary path.
    celery_first = is_critical or background_tasks is None

    if celery_first:
        try:
            dispatch_notification.apply_async(
                kwargs={
                    "user_id": str(user.id),
                    "type": type,
                    "title": title,
                    "body": body,
                    "payload": payload,
                    "is_critical": is_critical,
                }
            )
            return
        except Exception:
            # If the broker is down we'd rather deliver *something* than lose
            # a security alert. Fall through to the inline path.
            logger.exception(
                "Celery enqueue failed for notification %r — falling back to inline.",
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

    # Last-resort fire-and-forget inline call — only when no BackgroundTasks
    # object exists and we couldn't enqueue on Celery. We log loudly so this
    # path is visible in logs.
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
# Old call sites use ``schedule_notification(background_tasks, user, ...)``.
# Keep them working with the same signature; they continue to use the
# in-process FastAPI queue. New call sites should prefer
# ``enqueue_notification(...)`` so critical alerts are durable.


def schedule_notification(
    background_tasks: BackgroundTasks,
    user: User,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    is_critical: bool = False,
) -> None:
    """
    Schedule a notification for dispatch.

    For backwards compatibility this always uses the FastAPI in-process path
    regardless of ``is_critical``. New code should call
    :func:`enqueue_notification` directly so critical alerts are durable.
    """
    enqueue_notification(
        user=user,
        type=type,
        title=title,
        body=body,
        payload=payload,
        is_critical=False,  # legacy semantics — preserve
        background_tasks=background_tasks,
    )
