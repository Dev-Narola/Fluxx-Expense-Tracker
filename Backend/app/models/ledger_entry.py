"""Ledger Entry document model — borrow/lend transactions with settlements and SMS log."""
from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field, BaseModel
from typing import Optional, List
from datetime import datetime
from enum import Enum


class LedgerDirection(str, Enum):
    LENT = "lent"
    BORROWED = "borrowed"


class LedgerStatus(str, Enum):
    PENDING = "pending"
    PARTIALLY_SETTLED = "partially_settled"
    SETTLED = "settled"


class Settlement(BaseModel):
    amount: float
    date: datetime
    note: Optional[str] = None
    wallet_tx_id: Optional[PydanticObjectId] = None


class SmsLog(BaseModel):
    sent_at: datetime
    status: str  # "sent" | "failed" | "pending"
    type: str  # "auto" | "manual"
    twilio_sid: Optional[str] = None
    message_preview: Optional[str] = None


class LedgerEntry(Document):
    user_id: Indexed(PydanticObjectId)
    contact_id: Indexed(PydanticObjectId)
    direction: LedgerDirection
    amount: float
    date: Indexed(datetime)
    due_date: Optional[datetime] = None
    reason: Optional[str] = None
    status: LedgerStatus = LedgerStatus.PENDING
    remaining_amount: float
    settlements: List[Settlement] = []
    sms_log: List[SmsLog] = []
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "ledger_entries"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("contact_id", 1)],
            [("user_id", 1), ("status", 1)],
            [("due_date", 1)],
        ]
