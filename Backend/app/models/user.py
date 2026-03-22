"""User document model."""
from beanie import Document, Indexed
from pydantic import Field, EmailStr, BaseModel
from typing import Optional, List
from datetime import datetime
from enum import Enum


class AuthProvider(str, Enum):
    EMAIL = "email"
    GOOGLE = "google"
    APPLE = "apple"


class NotificationPreferences(BaseModel):
    subscription_reminders: bool = True
    budget_alerts: bool = True
    low_balance: bool = True
    daily_summary: bool = False
    quiet_hours_start: str = "22:00"
    quiet_hours_end: str = "08:00"
    sms_auto_send: bool = True


class User(Document):
    email: Indexed(EmailStr, unique=True)
    password_hash: Optional[str] = None
    name: str
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    auth_provider: AuthProvider = AuthProvider.EMAIL
    is_email_verified: bool = False
    pin_hash: Optional[str] = None
    biometric_enabled: bool = False
    low_balance_threshold: float = 500.0
    notification_preferences: NotificationPreferences = Field(
        default_factory=NotificationPreferences
    )
    fcm_tokens: List[str] = []
    is_active: bool = True
    deleted_at: Optional[datetime] = None
    last_login: Optional[datetime] = None
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "users"
        indexes = [
            [("email", 1)],
            [("created_at", -1)],
            [("is_active", 1)],
        ]
