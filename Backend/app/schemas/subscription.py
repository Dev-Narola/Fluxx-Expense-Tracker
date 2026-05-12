from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from app.models.subscription import SubscriptionCycle, SubscriptionStatus


class SubscriptionCreate(BaseModel):
    name: str
    amount: float
    cycle: SubscriptionCycle
    cycle_days: Optional[int] = None
    start_date: datetime
    category_id: Optional[str] = None
    is_trial: bool = False
    trial_end_date: Optional[datetime] = None
    auto_deduct: bool = True
    reminder_days: List[int] = [7, 3, 1]
    notes: Optional[str] = None


class SubscriptionUpdate(BaseModel):
    name: Optional[str] = None
    amount: Optional[float] = None
    cycle: Optional[SubscriptionCycle] = None
    cycle_days: Optional[int] = None
    start_date: Optional[datetime] = None
    category_id: Optional[str] = None
    is_trial: Optional[bool] = None
    trial_end_date: Optional[datetime] = None
    status: Optional[SubscriptionStatus] = None
    auto_deduct: Optional[bool] = None
    reminder_days: Optional[List[int]] = None
    notes: Optional[str] = None


class SubscriptionResponse(BaseModel):
    id: str = Field(alias="_id")
    name: str
    amount: float
    cycle: SubscriptionCycle
    cycle_days: Optional[int]
    start_date: datetime
    next_billing_date: datetime
    category_id: Optional[str]
    is_trial: bool
    trial_end_date: Optional[datetime]
    status: SubscriptionStatus
    auto_deduct: bool
    reminder_days: List[int]
    notes: Optional[str]
    logo_url: Optional[str]

    class Config:
        populate_by_name = True
