from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field, BaseModel
from typing import Optional, List, Annotated
from datetime import datetime, timezone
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
    status: str                        # "sent" | "failed" | "pending"
    type: str                          # "auto" | "manual"
    twilio_sid: Optional[str] = None
    message_preview: Optional[str] = None


class LedgerEntry(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    contact_id: Annotated[PydanticObjectId, Indexed()]
    direction: LedgerDirection
    amount: float
    date: Annotated[datetime, Indexed()]
    due_date: Optional[datetime] = None
    reason: Optional[str] = None
    status: LedgerStatus = LedgerStatus.PENDING
    remaining_amount: float
    added_to_wallet: bool = False  # borrowed money the user chose to add to their balance
    wallet_id: Optional[PydanticObjectId] = None  # the wallet it moved; repayments default to it
    settlements: List[Settlement] = []
    sms_log: List[SmsLog] = []
    # Linked contacts keep one copy each; both copies share link_id (the first copy's id).
    link_id: Optional[PydanticObjectId] = None
    is_mirror: bool = False  # the friend's copy: it never moved their wallet
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "ledger_entries"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("contact_id", 1)],
            [("user_id", 1), ("status", 1)],
            [("due_date", 1)],
            [("link_id", 1)],
            [("sms_log.twilio_sid", 1)],
        ]
