from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from app.models.expense import PaymentMethod, Recurrence


class ExpenseCreate(BaseModel):
    title: str
    amount: float
    category_id: str
    date: datetime
    payment_method: PaymentMethod
    note: Optional[str] = None
    is_recurring: bool = False
    recurrence: Optional[Recurrence] = None


class ExpenseUpdate(BaseModel):
    title: Optional[str] = None
    amount: Optional[float] = None
    category_id: Optional[str] = None
    date: Optional[datetime] = None
    payment_method: Optional[PaymentMethod] = None
    note: Optional[str] = None
    is_recurring: Optional[bool] = None
    recurrence: Optional[Recurrence] = None


class ExpenseResponse(BaseModel):
    id: str = Field(alias="_id")
    title: str
    amount: float
    category_id: str
    date: datetime
    payment_method: PaymentMethod
    note: Optional[str]
    bill_url: Optional[str]
    bill_thumbnail_url: Optional[str]
    is_recurring: bool
    recurrence: Optional[Recurrence]

    class Config:
        populate_by_name = True
