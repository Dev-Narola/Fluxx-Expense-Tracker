"""
Tests for the unified notification dispatcher (QStash edition).

After the Celery → QStash migration, ``enqueue_notification`` routes:

* ``is_critical=True`` → durable QStash publish
* Non-critical with ``background_tasks`` → FastAPI in-process (fast)
* Non-critical without ``background_tasks`` → durable QStash fallback

The function is now ``async def`` because QStash publishes over HTTP.
"""
from __future__ import annotations

from unittest.mock import AsyncMock, MagicMock, patch

import pytest


class _MockUser:
    id = "65a000000000000000000001"


# ── Critical → QStash durable path ─────────────────────────────────────


@pytest.mark.asyncio
async def test_enqueue_routes_critical_to_qstash():
    """``is_critical=True`` must use QStash even when BackgroundTasks is given."""
    from app.background import notification_tasks as nt

    fake_publish = AsyncMock()
    user = _MockUser()
    bg = MagicMock()

    with patch.object(nt, "publish_task", fake_publish):
        await nt.enqueue_notification(
            user=user,
            type="security_login",
            title="New login",
            body="Hi",
            is_critical=True,
            background_tasks=bg,
        )

    fake_publish.assert_awaited_once()
    bg.add_task.assert_not_called()


# ── Non-critical with BackgroundTasks → fast inline ────────────────────


@pytest.mark.asyncio
async def test_enqueue_routes_non_critical_to_background_when_supplied():
    from app.background import notification_tasks as nt

    fake_publish = AsyncMock()
    user = _MockUser()
    bg = MagicMock()

    with patch.object(nt, "publish_task", fake_publish):
        await nt.enqueue_notification(
            user=user,
            type="expense_saved",
            title="Saved",
            body="",
            is_critical=False,
            background_tasks=bg,
        )

    bg.add_task.assert_called_once()
    fake_publish.assert_not_awaited()


# ── Non-critical, no BackgroundTasks → QStash fallback ─────────────────


@pytest.mark.asyncio
async def test_enqueue_falls_back_to_qstash_when_no_background_tasks():
    """No BackgroundTasks → durable QStash publish (worker-context callers)."""
    from app.background import notification_tasks as nt

    fake_publish = AsyncMock()
    user = _MockUser()

    with patch.object(nt, "publish_task", fake_publish):
        await nt.enqueue_notification(
            user=user,
            type="expense_saved",
            title="Saved",
            body="",
            is_critical=False,
            background_tasks=None,
        )

    fake_publish.assert_awaited_once()


# ── QStash unreachable → fall back to inline BackgroundTasks ───────────


@pytest.mark.asyncio
async def test_enqueue_critical_falls_back_to_inline_if_qstash_down():
    """If QStash is unreachable we still want *some* path to fire."""
    from app.background import notification_tasks as nt

    fake_publish = AsyncMock(side_effect=ConnectionError("qstash down"))
    user = _MockUser()
    bg = MagicMock()

    with patch.object(nt, "publish_task", fake_publish):
        await nt.enqueue_notification(
            user=user,
            type="security_login",
            title="",
            body="",
            is_critical=True,
            background_tasks=bg,
        )

    fake_publish.assert_awaited_once()
    bg.add_task.assert_called_once()


# ── Legacy schedule_notification shim ──────────────────────────────────


def test_schedule_notification_legacy_uses_inline_only():
    """``schedule_notification`` is a sync shim that always uses BackgroundTasks.

    Even with ``is_critical=True`` the legacy wrapper preserves old
    semantics so existing call sites don't suddenly start hitting QStash.
    """
    from app.background import notification_tasks as nt

    fake_publish = AsyncMock()
    user = _MockUser()
    bg = MagicMock()

    with patch.object(nt, "publish_task", fake_publish):
        nt.schedule_notification(
            background_tasks=bg,
            user=user,
            type="security_login",
            title="New login",
            body="Hi",
            is_critical=True,  # ignored — legacy semantics preserved
        )

    bg.add_task.assert_called_once()
    fake_publish.assert_not_awaited()