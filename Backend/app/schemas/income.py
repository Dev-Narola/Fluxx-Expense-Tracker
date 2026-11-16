from datetime import datetime
from typing import Optional

from beanie import PydanticObjectId
from pydantic import BaseModel, Field

from app.models.income_entry import IncomeSource


class IncomeCreate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    amount: float = Field(gt=0)
    source: IncomeSource
    date: datetime
    note: str = Field(default="", max_length=200)
    transaction_type: str = "cash"
    is_recurring: bool = False
    recurrence_day: Optional[int] = Field(default=None, ge=1, le=31)  # defaults to the date's day
    wallet_id: Optional[PydanticObjectId] = None  # the default wallet when not given


class IncomeUpdate(BaseModel):
    """Every field optional: only what is sent gets changed."""

    title: Optional[str] = Field(default=None, min_length=1, max_length=200)
    amount: Optional[float] = Field(default=None, gt=0)
    source: Optional[IncomeSource] = None
    date: Optional[datetime] = None
    note: Optional[str] = Field(default=None, max_length=200)
    transaction_type: Optional[str] = None
    is_recurring: Optional[bool] = None
    recurrence_day: Optional[int] = Field(default=None, ge=1, le=31)
    wallet_id: Optional[PydanticObjectId] = None
