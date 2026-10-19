"""Ledger router — borrow/lend entries, settlements, SMS."""
import re
from datetime import datetime, timezone
from typing import Any, Optional

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Query, status

from app.models.contact import Contact
from app.models.ledger_entry import LedgerDirection, LedgerEntry, LedgerStatus, Settlement, SmsLog
from app.models.user import User
from app.models.wallet import Wallet
from app.models.wallet_transaction import (
    WalletTransaction, WalletTransactionSource, WalletTransactionType,
)
from app.schemas.ledger import LedgerEntryCreate, LedgerEntryUpdate, SettlementCreate
from app.services.twilio_service import TwilioService
from app.services.wallet_service import WalletService
from app.utils.dependencies import get_current_user

router = APIRouter()


def _serialize_contact(contact: Contact) -> dict:
    return {
        "_id": str(contact.id),
        "name": contact.name,
        "phone": contact.phone,
        "photo_url": contact.photo_url,
        "net_balance": contact.net_balance,
        "created_at": contact.created_at.isoformat(),
    }


def _serialize_ledger_entry(entry: LedgerEntry, contact: Optional[Contact] = None) -> dict[str, Any]:
    payload: dict[str, Any] = {
        "_id": str(entry.id),
        "contact_id": str(entry.contact_id),
        "direction": entry.direction.value,
        "amount": entry.amount,
        "date": entry.date.isoformat(),
        "due_date": entry.due_date.isoformat() if entry.due_date else None,
        "reason": entry.reason,
        "status": entry.status.value,
        "remaining_amount": entry.remaining_amount,
        "settlements": [
            {
                "amount": settlement.amount,
                "date": settlement.date.isoformat(),
                "note": settlement.note,
                "wallet_tx_id": (
                    str(settlement.wallet_tx_id) if settlement.wallet_tx_id else None
                ),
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
        payload["contact"] = _serialize_contact(contact)
    return payload


async def _get_contact_for_user(contact_id: str, current_user: User) -> Contact:
    contact = await Contact.get(contact_id)
    if not contact or contact.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Contact not found.")
    return contact


async def _get_entry_for_user(entry_id: str, current_user: User) -> LedgerEntry:
    entry = await LedgerEntry.get(entry_id)
    if not entry or entry.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Ledger entry not found.")
    return entry


def _e164(phone: str) -> str:
    digits = re.sub(r"\D", "", phone)
    if not phone.strip().startswith("+") and len(digits) == 10:
        return "+91" + digits  # v1 is India-only (PRD §1.4)
    return "+" + digits


def _auto_sms_body(kind: str, entry: LedgerEntry, contact: Contact, user: User, amount: float = 0.0) -> str:
    if kind == "settlement":
        return (
            f"Hi {contact.name}, {user.name} has recorded a repayment of ₹{amount:,.2f}. "
            f"Remaining: ₹{entry.remaining_amount:,.2f}. — Sent via Flux"
        )
    action = (
        f"lending ₹{entry.amount:,.2f} to you"
        if entry.direction == LedgerDirection.LENT
        else f"borrowing ₹{entry.amount:,.2f} from you"
    )
    reason = f" Reason: {entry.reason}." if entry.reason else ""
    return (
        f"Hi {contact.name}, {user.name} has recorded {action} on "
        f"{entry.date.strftime('%d %b %Y')}.{reason} — Sent via Flux"
    )


async def _send_entry_sms(entry: LedgerEntry, contact: Contact, body: str, kind: str) -> dict[str, Any]:
    """Send via Twilio and append the outcome to the entry's SMS log."""
    result = await TwilioService.send_sms(to_phone=_e164(contact.phone), body=body)
    log = SmsLog(
        sent_at=datetime.now(timezone.utc),
        status="sent" if result.get("ok") else "failed",
        type=kind,
        twilio_sid=result.get("sid"),
        message_preview=body[:160],
    )
    # $push so a concurrent settle/edit isn't overwritten by a stale document.
    await LedgerEntry.find_one(LedgerEntry.id == entry.id).update(
        {"$push": {"sms_log": log.model_dump()}}
    )
    entry.sms_log.append(log)
    return result


def _queue_auto_sms(
    send_sms: bool, background_tasks: BackgroundTasks, user: User,
    entry: LedgerEntry, contact: Contact, body: str,
) -> None:
    # Opt-in per request: the app normally opens the phone's own SMS composer
    # instead, so Twilio only sends when the client asks for it.
    if send_sms and user.notification_preferences.sms_delivery:
        background_tasks.add_task(_send_entry_sms, entry, contact, body, "auto")


async def _apply_contact_balance_delta(contact: Contact, delta: float) -> None:
    contact.net_balance += delta
    await contact.save()


@router.get("/summary")
async def ledger_summary(current_user: User = Depends(get_current_user)) -> Any:
    contacts = await Contact.find(Contact.user_id == current_user.id).to_list()
    you_are_owed = sum(max(contact.net_balance, 0.0) for contact in contacts)
    you_owe = abs(sum(min(contact.net_balance, 0.0) for contact in contacts))

    return {
        "you_are_owed": you_are_owed,
        "you_owe": you_owe,
        "net_balance": you_are_owed - you_owe,
        "contacts_owed_count": sum(1 for contact in contacts if contact.net_balance > 0),
        "contacts_owe_count": sum(1 for contact in contacts if contact.net_balance < 0),
        "contact_count": len(contacts),
        "updated_at": datetime.now(timezone.utc).isoformat(),
    }


@router.get("")
async def list_entries(
    skip: int = 0,
    limit: int = 20,
    contact_id: Optional[str] = Query(default=None),
    status_filter: Optional[LedgerStatus] = Query(default=None, alias="status"),
    current_user: User = Depends(get_current_user),
) -> Any:
    query: dict[str, Any] = {"user_id": current_user.id}
    if contact_id:
        contact = await _get_contact_for_user(contact_id, current_user)
        query["contact_id"] = contact.id
    if status_filter:
        query["status"] = status_filter

    entries = (
        await LedgerEntry.find(query)
        .sort("-date")
        .skip(skip)
        .limit(limit)
        .to_list()
    )

    contacts = {}
    if entries:
        contact_docs = await Contact.find(
            {
                "_id": {"$in": [entry.contact_id for entry in entries]},
                "user_id": current_user.id,
            }
        ).to_list()
        contacts = {str(contact.id): contact for contact in contact_docs}

    return [
        _serialize_ledger_entry(entry, contact=contacts.get(str(entry.contact_id)))
        for entry in entries
    ]


@router.post("", status_code=status.HTTP_201_CREATED)
async def add_entry(
    req: LedgerEntryCreate,
    background_tasks: BackgroundTasks,
    send_sms: bool = Query(default=False),
    current_user: User = Depends(get_current_user),
) -> Any:
    contact = await _get_contact_for_user(req.contact_id, current_user)

    entry = LedgerEntry(
        user_id=current_user.id,
        contact_id=contact.id,
        direction=req.direction,
        amount=req.amount,
        date=req.date,
        due_date=req.due_date,
        reason=req.reason,
        status=LedgerStatus.PENDING,
        remaining_amount=req.amount,
    )
    await entry.insert()

    balance_delta = req.amount if req.direction == LedgerDirection.LENT else -req.amount
    await _apply_contact_balance_delta(contact, balance_delta)

    if req.direction == LedgerDirection.LENT:
        wallet = await Wallet.find_one(
            Wallet.user_id == current_user.id,
            Wallet.is_default == True,
        )
        if wallet:
            await WalletService.create_transaction(
                user_id=str(current_user.id),
                wallet_id=str(wallet.id),
                amount=req.amount,
                txn_type=WalletTransactionType.DEBIT,
                source=WalletTransactionSource.LENT,
                reference_id=str(entry.id),
                description=f"Lent to {contact.name}",
            )

    _queue_auto_sms(
        send_sms, background_tasks, current_user, entry, contact,
        _auto_sms_body(entry.direction.value, entry, contact, current_user),
    )
    return _serialize_ledger_entry(entry, contact=contact)


@router.put("/{entry_id}")
async def update_entry(
    entry_id: str,
    req: LedgerEntryUpdate,
    current_user: User = Depends(get_current_user),
) -> Any:
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(str(entry.contact_id), current_user)

    if req.reason is not None:
        entry.reason = req.reason
    if req.due_date is not None:
        entry.due_date = req.due_date
    if req.status is not None:
        if req.status == LedgerStatus.SETTLED and entry.remaining_amount > 0:
            raise HTTPException(
                status_code=422,
                detail="Use settlement endpoint to mark an entry as settled.",
            )
        entry.status = req.status

    entry.updated_at = datetime.now(timezone.utc)
    await entry.save()
    return _serialize_ledger_entry(entry, contact=contact)


@router.post("/{entry_id}/settle")
async def settle_entry(
    entry_id: str,
    req: SettlementCreate,
    background_tasks: BackgroundTasks,
    send_sms: bool = Query(default=False),
    current_user: User = Depends(get_current_user),
) -> Any:
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(str(entry.contact_id), current_user)

    if req.amount <= 0:
        raise HTTPException(status_code=422, detail="Settlement amount must be positive.")
    if req.amount > entry.remaining_amount:
        raise HTTPException(
            status_code=422,
            detail="Settlement amount cannot exceed remaining balance.",
        )

    wallet_tx_id = None
    if entry.direction == LedgerDirection.LENT:
        wallet = await Wallet.find_one(
            Wallet.user_id == current_user.id,
            Wallet.is_default == True,
        )
        if wallet:
            wallet_tx = await WalletService.create_transaction(
                user_id=str(current_user.id),
                wallet_id=str(wallet.id),
                amount=req.amount,
                txn_type=WalletTransactionType.CREDIT,
                source=WalletTransactionSource.REPAYMENT_RECEIVED,
                reference_id=str(entry.id),
                description=f"Repayment from {contact.name}",
            )
            wallet_tx_id = wallet_tx.id

    settlement = Settlement(
        amount=req.amount,
        date=req.date,
        note=req.note,
        wallet_tx_id=wallet_tx_id,
    )
    entry.settlements.append(settlement)
    entry.remaining_amount = max(entry.remaining_amount - req.amount, 0.0)
    entry.status = (
        LedgerStatus.SETTLED
        if entry.remaining_amount == 0
        else LedgerStatus.PARTIALLY_SETTLED
    )
    entry.updated_at = datetime.now(timezone.utc)

    balance_delta = -req.amount if entry.direction == LedgerDirection.LENT else req.amount
    await _apply_contact_balance_delta(contact, balance_delta)

    await entry.save()
    _queue_auto_sms(
        send_sms, background_tasks, current_user, entry, contact,
        _auto_sms_body("settlement", entry, contact, current_user, amount=req.amount),
    )
    return _serialize_ledger_entry(entry, contact=contact)


@router.post("/{entry_id}/sms")
async def send_entry_sms(
    entry_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Manually send a reminder SMS for an outstanding entry."""
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(str(entry.contact_id), current_user)
    if entry.status == LedgerStatus.SETTLED:
        raise HTTPException(status_code=422, detail="Entry is already settled.")

    body = TwilioService._compose_loan_reminder(
        contact_name=contact.name,
        amount=entry.remaining_amount,
        due_date_iso=entry.due_date.strftime("%d %b %Y") if entry.due_date else None,
        direction=entry.direction.value,
        user_name=current_user.name,
    )
    result = await _send_entry_sms(entry, contact, body, "manual")
    if not result.get("ok"):
        raise HTTPException(status_code=502, detail=f"SMS could not be sent: {result.get('error')}")
    return _serialize_ledger_entry(entry, contact=contact)


@router.delete("/{entry_id}")
async def delete_entry(
    entry_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Delete an entry and undo its effect on the contact balance and wallet."""
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(str(entry.contact_id), current_user)

    outstanding = entry.remaining_amount if entry.direction == LedgerDirection.LENT else -entry.remaining_amount
    await _apply_contact_balance_delta(contact, -outstanding)
    # Same approach as expense delete: drop the wallet transactions this entry created.
    await WalletTransaction.find(
        WalletTransaction.user_id == current_user.id,
        WalletTransaction.reference_id == entry.id,
    ).delete()
    await entry.delete()
    return {"message": "Ledger entry deleted."}
