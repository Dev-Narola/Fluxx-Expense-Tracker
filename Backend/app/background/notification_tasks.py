import logging
import asyncio
from typing import Optional, Dict, Any

from fastapi import BackgroundTasks
from app.models.user import User
from app.services.notification_service import NotificationService

logger = logging.getLogger(__name__)

def schedule_notification(
    background_tasks: BackgroundTasks,
    user: User,
    type: str,
    title: str,
    body: str,
    payload: Optional[Dict[str, Any]] = None,
    is_critical: bool = False
):
    """
    Helper function to enqueue a notification dispatch in FastAPI BackgroundTasks.
    It calls the NotificationService.dispatch inside an asyncio context.
    """
    
    async def _send():
        try:
            await NotificationService.dispatch(
                user=user,
                type=type,
                title=title,
                body=body,
                payload=payload,
                is_critical=is_critical
            )
        except Exception as e:
            logger.exception(f"Failed to process background notification for user {user.id}: {e}")

    background_tasks.add_task(lambda: asyncio.create_task(_send()))
