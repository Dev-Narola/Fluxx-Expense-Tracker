from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field, BaseModel
from typing import Optional, List, Any, Annotated
from datetime import datetime, timezone
from enum import Enum


class PaymentMethod(str, Enum):
    CASH = "cash"
    UPI = "upi"
    CARD = "card"
    NETBANKING = "netbanking"
    OTHER = "other"


class RecurrenceCycle(str, Enum):
    DAILY = "daily"
    WEEKLY = "weekly"
    MONTHLY = "monthly"
    YEARLY = "yearly"


class Recurrence(BaseModel):
    cycle: RecurrenceCycle
    next_date: datetime
    is_active: bool = True


class ExpenseHistoryEntry(BaseModel):
    changed_at: datetime
    changed_field: str
    old_value: Any
    new_value: Any


class Expense(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    wallet_id: Optional[PydanticObjectId] = None
    title: str
    amount: float
    category_id: PydanticObjectId
    date: Annotated[datetime, Indexed()]
    payment_method: PaymentMethod
    note: Optional[str] = None
    bill_url: Optional[str] = None
    bill_thumbnail_url: Optional[str] = None
    is_recurring: bool = False
    recurrence: Optional[Recurrence] = None
    is_deleted: bool = False
    deleted_at: Optional[datetime] = None
    history: List[ExpenseHistoryEntry] = []
    source: str = "manual"  # "manual" | "sms" | "statement"
    external_id: Optional[str] = None  # fingerprint that stops the same import landing twice
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "expenses"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("date", -1)],
            [("user_id", 1), ("is_deleted", 1)],
            [("user_id", 1), ("category_id", 1)],
            [("is_deleted", 1), ("deleted_at", 1)],
            [("user_id", 1), ("external_id", 1)],
        ]
