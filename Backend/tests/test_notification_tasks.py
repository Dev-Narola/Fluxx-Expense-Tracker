"""
Tests for the unified notification dispatcher (Batch 4B).

The function ``enqueue_notification`` must:
  * Route ``is_critical=True`` notifications through Celery (durable).
  * Route non-critical notifications through FastAPI BackgroundTasks when
    one is supplied (fast path).
  * Fall back to Celery when no BackgroundTasks is supplied (called from a
    non-request context, e.g. a Celery worker itself).
"""
from __future__ import annotations

from unittest.mock import AsyncMock, MagicMock, patch

import pytest


class _MockUser:
    id = "65a000000000000000000001"


def test_enqueue_routes_critical_to_celery():
    """
    When ``is_critical=True`` we must use Celery regardless of whether
    a BackgroundTasks is supplied — durability wins.
    """
    from app.background import notification_tasks as nt

    fake_task = MagicMock()
    fake_task.apply_async = MagicMock()
    # Re-bind module-level reference for this test.
    nt.dispatch_notification = fake_task  # type: ignore[assignment]

    user = _MockUser()
    bg = MagicMock()  # BackgroundTasks supplied but we should still use Celery

    nt.enqueue_notification(
        user=user,
        type="security_login",
        title="New login",
        body="Hi",
        is_critical=True,
        background_tasks=bg,
    )

    fake_task.apply_async.assert_called_once()
    bg.add_task.assert_not_called()


def test_enqueue_routes_non_critical_to_background_when_supplied():
    from app.background import notification_tasks as nt

    fake_task = MagicMock()
    fake_task.apply_async = MagicMock()
    nt.dispatch_notification = fake_task  # type: ignore[assignment]

    user = _MockUser()
    bg = MagicMock()

    nt.enqueue_notification(
        user=user,
        type="expense_saved",
        title="Saved",
        body="",
        is_critical=False,
        background_tasks=bg,
    )

    bg.add_task.assert_called_once()
    fake_task.apply_async.assert_not_called()


def test_enqueue_falls_back_to_celery_when_no_background_tasks():
    """
    Non-critical path with *no* BackgroundTasks object — call originates
    from a worker, not a request. We should still go through Celery so
    the operation is observable and retryable.
    """
    from app.background import notification_tasks as nt

    fake_task = MagicMock()
    fake_task.apply_async = MagicMock()
    nt.dispatch_notification = fake_task  # type: ignore[assignment]

    user = _MockUser()

    nt.enqueue_notification(
        user=user,
        type="expense_saved",
        title="Saved",
        body="",
        is_critical=False,
        background_tasks=None,
    )

    fake_task.apply_async.assert_called_once()


def test_enqueue_critical_falls_back_to_inline_if_broker_down():
    """
    If the broker is unreachable we still want *some* path to fire the
    notification — falling back to inline is preferable to dropping the
    message entirely.
    """
    from app.background import notification_tasks as nt

    fake_task = MagicMock()
    fake_task.apply_async = MagicMock(side_effect=ConnectionError("broker down"))
    nt.dispatch_notification = fake_task  # type: ignore[assignment]

    user = _MockUser()
    bg = MagicMock()

    nt.enqueue_notification(
        user=user,
        type="security_login",
        title="",
        body="",
        is_critical=True,
        background_tasks=bg,
    )

    fake_task.apply_async.assert_called_once()
    bg.add_task.assert_called_once()


def test_schedule_notification_legacy_uses_inline_only():
    """
    The legacy ``schedule_notification`` shim must preserve old semantics
    (always inline) so existing callers don't suddenly start hitting the
    broker after a deploy.
    """
    from app.background import notification_tasks as nt

    fake_task = MagicMock()
    fake_task.apply_async = MagicMock()
    nt.dispatch_notification = fake_task  # type: ignore[assignment]

    user = _MockUser()
    bg = MagicMock()

    nt.schedule_notification(
        background_tasks=bg,
        user=user,
        type="security_login",
        title="New login",
        body="Hi",
        is_critical=True,  # ignored for legacy call-site
    )

    bg.add_task.assert_called_once()
    fake_task.apply_async.assert_not_called()
