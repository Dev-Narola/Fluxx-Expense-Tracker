from beanie import Document, Indexed
from pydantic import Field
from typing import Optional, Annotated
from datetime import datetime, timezone
from enum import Enum

class Platform(str, Enum):
    IOS = "ios"
    ANDROID = "android"
    WEB = "web"

class DeviceToken(Document):
    user_id: str
    fcm_token: Annotated[str, Indexed(unique=True)]
    device_id: Optional[str] = None
    platform: Platform
    is_active: bool = True
    last_used_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "device_tokens"
        indexes = [
            [("user_id", 1)],
            [("is_active", 1)]
        ]
