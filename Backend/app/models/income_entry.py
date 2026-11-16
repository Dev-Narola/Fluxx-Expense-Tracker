from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Optional, Annotated
from datetime import datetime, timezone
from enum import Enum


class IncomeSource(str, Enum):
    SALARY = "salary"
    FREELANCE = "freelance"
    BUSINESS = "business"
    BONUS = "bonus"
    INVESTMENT = "investment"
    GIFT = "gift"
    CASH = "cash"
    OTHER = "other"


class IncomeEntry(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    title: str
    amount: float
    source: IncomeSource
    date: Annotated[datetime, Indexed()]
    note: Optional[str] = None
    wallet_id: Optional[PydanticObjectId] = None  # None: saved before wallets were chosen; the default
    transaction_type: Optional[str] = "cash"
    is_recurring: bool = False
    recurrence_day: Optional[int] = None
    next_date: Optional[datetime] = None
    source_type: str = "manual"  # "manual" | "sms" | "statement"
    external_id: Optional[str] = None
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "income_entries"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("date", -1)],
            [("user_id", 1), ("source", 1)],
            [("user_id", 1), ("is_recurring", 1)],
            [("user_id", 1), ("external_id", 1)],
            [("is_recurring", 1), ("next_date", 1)],
        ]
