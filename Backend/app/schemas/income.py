from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from app.models.income_entry import IncomeSource


class IncomeCreate(BaseModel):
    title: str
    amount: float
    source: IncomeSource
    date: datetime
    note: Optional[str] = None
    is_recurring: bool = False
    recurrence_day: Optional[int] = None
    transaction_type: str = "cash"


class IncomeUpdate(BaseModel):
    title: Optional[str] = None
    amount: Optional[float] = None
    source: Optional[IncomeSource] = None
    date: Optional[datetime] = None
    note: Optional[str] = None
    is_recurring: Optional[bool] = None
    recurrence_day: Optional[int] = None
    transaction_type: Optional[str] = None


class IncomeResponse(BaseModel):
    id: str = Field(alias="_id")
    title: str
    amount: float
    source: IncomeSource
    date: datetime
    note: Optional[str]
    is_recurring: bool
    recurrence_day: Optional[int]
    transaction_type: str

    class Config:
        populate_by_name = True
