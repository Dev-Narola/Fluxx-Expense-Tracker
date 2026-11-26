from beanie import Document, Indexed
from pydantic import Field, EmailStr, BaseModel
from typing import Annotated, Dict, List, Optional
from datetime import datetime, timezone
from enum import Enum


class AuthProvider(str, Enum):
    EMAIL = "email"
    GOOGLE = "google"
    APPLE = "apple"


class NotificationPreferences(BaseModel):
    # Wallet & Balance
    low_balance: bool = True
    income_added: bool = True
    
    # Expenses
    expense_saved: bool = True
    recurring_expense_reminders: bool = True
    budget_warnings: bool = True
    
    # Subscriptions
    sub_7_days: bool = True
    sub_3_days: bool = True
    sub_1_day: bool = True
    sub_renewed: bool = True
    sub_trial_ending: bool = True
    
    # Borrow & Lend
    sms_delivery: bool = True
    loan_due: bool = True
    settlement: bool = True
    
    # General
    daily_summary: bool = False

    # Quiet Hours
    quiet_hours_enabled: bool = True
    quiet_hours_start: str = "22:00"
    quiet_hours_end: str = "08:00"
    timezone: str = "Asia/Kolkata"


class User(Document):
    email: Annotated[EmailStr, Indexed(unique=True)]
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
    is_active: bool = True
    # Budgets live per user because default categories are shared by everyone.
    category_budgets: Dict[str, float] = Field(default_factory=dict)  # category id -> monthly budget
    sms_templates: Dict[str, str] = Field(default_factory=dict)  # kind -> custom text
    password_history: List[str] = Field(default_factory=list)  # hashes of the last 3 passwords
    pin_failed_attempts: int = 0
    pin_cooldown_until: Optional[datetime] = None
    pin_locked: bool = False
    last_login: Optional[datetime] = None
    created_at: datetime = Field(default_factory= lambda: datetime.now(timezone.utc))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    @property
    def has_pin(self) -> bool:
        return self.pin_hash is not None

    class Settings:
        name = "users"
        indexes = [
            [("created_at", -1)],
            [("is_active", 1)],
            [("phone", 1)],  # links borrow/lend contacts to the friend's account
        ]
