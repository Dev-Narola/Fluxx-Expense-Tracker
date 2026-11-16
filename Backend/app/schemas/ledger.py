from datetime import datetime
from typing import Any, Dict, Optional

from beanie import PydanticObjectId
from pydantic import BaseModel, Field

from app.models.contact import Contact
from app.models.ledger_entry import LedgerDirection, LedgerEntry


class LedgerEntryCreate(BaseModel):
    contact_id: PydanticObjectId
    direction: LedgerDirection
    amount: float = Field(gt=0)
    date: datetime
    due_date: Optional[datetime] = None
    reason: Optional[str] = Field(default=None, max_length=200)
    add_to_wallet: bool = False  # borrowed money only: PRD 4.5.2
    wallet_id: Optional[PydanticObjectId] = None  # the default wallet when not given


class LedgerEntryUpdate(BaseModel):
    amount: Optional[float] = Field(default=None, gt=0)
    date: Optional[datetime] = None
    due_date: Optional[datetime] = None
    reason: Optional[str] = Field(default=None, max_length=200)


class SettlementCreate(BaseModel):
    amount: float = Field(gt=0)
    date: datetime
    note: Optional[str] = Field(default=None, max_length=200)
    wallet_id: Optional[PydanticObjectId] = None  # the entry's own wallet when not given


class SmsTemplatesUpdate(BaseModel):
    """Kind -> text. An empty text goes back to the default for that kind."""

    templates: Dict[str, str]


def serialize_contact(contact: Contact, last_entry: Optional[LedgerEntry] = None) -> Dict[str, Any]:
    payload: Dict[str, Any] = {
        "_id": str(contact.id),
        "name": contact.name,
        "phone": contact.phone,
        "photo_url": contact.photo_url,
        "net_balance": contact.net_balance,
        "auto_sms": contact.auto_sms,
        "created_at": contact.created_at.isoformat(),
    }
    if last_entry:
        payload["last_entry"] = {
            "_id": str(last_entry.id),
            "direction": last_entry.direction.value,
            "amount": last_entry.amount,
            "remaining_amount": last_entry.remaining_amount,
            "status": last_entry.status.value,
            "reason": last_entry.reason,
            "date": last_entry.date.isoformat(),
        }
    return payload


def serialize_ledger_entry(entry: LedgerEntry, contact: Optional[Contact] = None) -> Dict[str, Any]:
    payload: Dict[str, Any] = {
        "_id": str(entry.id),
        "contact_id": str(entry.contact_id),
        "direction": entry.direction.value,
        "amount": entry.amount,
        "date": entry.date.isoformat(),
        "due_date": entry.due_date.isoformat() if entry.due_date else None,
        "reason": entry.reason,
        "status": entry.status.value,
        "remaining_amount": entry.remaining_amount,
        "added_to_wallet": entry.added_to_wallet,
        "wallet_id": str(entry.wallet_id) if entry.wallet_id else None,
        "settlements": [
            {
                "amount": settlement.amount,
                "date": settlement.date.isoformat(),
                "note": settlement.note,
                "wallet_tx_id": str(settlement.wallet_tx_id) if settlement.wallet_tx_id else None,
            }
            for settlement in entry.settlements
        ],
        "sms_log": [
            {
                "sent_at": sms.sent_at.isoformat(),
                "status": sms.status,
                "type": sms.type,
                "twilio_sid": sms.twilio_sid,
                "message_preview": sms.message_preview,
            }
            for sms in entry.sms_log
        ],
        "created_at": entry.created_at.isoformat(),
        "updated_at": entry.updated_at.isoformat(),
    }
    if contact is not None:
        payload["contact"] = serialize_contact(contact)
    return payload
