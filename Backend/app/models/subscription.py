from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Optional, List, Annotated
from datetime import datetime, timezone
from enum import Enum


class SubscriptionStatus(str, Enum):
    ACTIVE = "active"
    TRIAL = "trial"
    PAUSED = "paused"
    CANCELLED = "cancelled"


class SubscriptionCycle(str, Enum):
    WEEKLY = "weekly"
    MONTHLY = "monthly"
    YEARLY = "yearly"
    CUSTOM = "custom"


class Subscription(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    name: str
    amount: float
    cycle: SubscriptionCycle
    cycle_days: Optional[int] = None
    start_date: datetime
    next_billing_date: Annotated[datetime, Indexed()]
    category_id: Optional[PydanticObjectId] = None
    is_trial: bool = False
    trial_end_date: Optional[datetime] = None
    status: SubscriptionStatus = SubscriptionStatus.ACTIVE
    auto_deduct: bool = True
    wallet_id: Optional[PydanticObjectId] = None  # pays from here; the default wallet when None
    reminder_days: List[int] = [7, 3, 1]
    notes: Optional[str] = None
    logo_url: Optional[str] = None
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    @property
    def monthly_cost(self) -> float:
        if self.cycle == SubscriptionCycle.WEEKLY:
            return self.amount * 52 / 12
        if self.cycle == SubscriptionCycle.YEARLY:
            return self.amount / 12
        if self.cycle == SubscriptionCycle.CUSTOM and self.cycle_days:
            return self.amount * 365.25 / 12 / self.cycle_days
        return self.amount

    class Settings:
        name = "subscriptions"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("status", 1)],
            [("next_billing_date", 1)],
            [("status", 1), ("next_billing_date", 1)],
        ]
