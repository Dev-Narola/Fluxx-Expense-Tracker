from beanie import Document, Indexed
from pydantic import Field
from typing import Optional, Dict, Any, Annotated
from datetime import datetime, timezone
from enum import Enum

class NotificationDeliveryStatus(str, Enum):
    PENDING = "pending"       # Scheduled / waiting for quiet hours
    SENT = "sent"
    FAILED = "failed"

class Notification(Document):
    user_id: Annotated[str, Indexed]
    type: str # e.g. "subscription_due", "security", "low_balance"
    title: str
    body: str
    payload: Dict[str, Any] = Field(default_factory=dict)
    
    is_read: bool = False
    delivery_status: NotificationDeliveryStatus = NotificationDeliveryStatus.SENT
    
    # Scheduling & Delivery times
    scheduled_for: Optional[datetime] = None
    sent_at: Optional[datetime] = None
    
    error_message: Optional[str] = None
    dedupe_key: Optional[str] = None  # stops job retries sending the same alert twice
    
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "notifications"
        indexes = [
            [("user_id", 1), ("created_at", -1)],
            [("user_id", 1), ("is_read", 1)],
            [("delivery_status", 1), ("scheduled_for", 1)],
            [("user_id", 1), ("dedupe_key", 1)],
        ]
