"""Send a notification after the response has gone out, without failing the request."""
from __future__ import annotations

import logging
from typing import Any, Dict, Optional

from fastapi import BackgroundTasks

from app.models.user import User
from app.services.notification_service import NotificationService

logger = logging.getLogger(__name__)


async def send_notification_safely(user: User, **kwargs: Any) -> None:
    """Notifications are best effort: a push failure must never break the caller."""
    try:
        await NotificationService.dispatch(user=user, **kwargs)
    except Exception:
        logger.exception("Notification failed (user=%s, type=%s)", user.id, kwargs.get("type"))


def schedule_notification(
    background_tasks: BackgroundTasks,
    user: User,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    is_critical: bool = False,
) -> None:
    background_tasks.add_task(
        send_notification_safely, user,
        type=type, title=title, body=body, payload=payload or {}, is_critical=is_critical,
    )
