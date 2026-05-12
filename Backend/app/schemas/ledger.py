from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from app.models.ledger_entry import LedgerDirection, LedgerStatus, Settlement, SmsLog


class LedgerEntryCreate(BaseModel):
    contact_id: str
    direction: LedgerDirection
    amount: float
    date: datetime
    due_date: Optional[datetime] = None
    reason: Optional[str] = None


class LedgerEntryUpdate(BaseModel):
    status: Optional[LedgerStatus] = None
    due_date: Optional[datetime] = None
    reason: Optional[str] = None


class SettlementCreate(BaseModel):
    amount: float
    date: datetime
    note: Optional[str] = None


class LedgerEntryResponse(BaseModel):
    id: str = Field(alias="_id")
    contact_id: str
    direction: LedgerDirection
    amount: float
    date: datetime
    due_date: Optional[datetime]
    reason: Optional[str]
    status: LedgerStatus
    remaining_amount: float
    settlements: List[Settlement]
    sms_log: List[SmsLog]

    class Config:
        populate_by_name = True
