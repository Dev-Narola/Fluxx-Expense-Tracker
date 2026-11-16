"""Ledger router — borrow/lend entries, settlements, SMS."""
import re
from datetime import datetime, timezone
from typing import Any, Optional

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Query, status

from app.background.notification_tasks import schedule_notification, send_notification_safely
from app.models.contact import Contact
from app.models.ledger_entry import LedgerDirection, LedgerEntry, LedgerStatus, Settlement, SmsLog
from app.models.user import User
from app.models.wallet import Wallet
from app.models.wallet_transaction import (
    WalletTransaction, WalletTransactionSource, WalletTransactionType,
)
from app.schemas.ledger import (
    LedgerEntryCreate, LedgerEntryUpdate, SettlementCreate, SmsTemplatesUpdate,
    serialize_ledger_entry,
)
from app.services.alert_service import check_low_balance
from app.services.twilio_service import (
    DEFAULT_SMS_TEMPLATES, SMS_PLACEHOLDERS, TwilioService, render_sms, validate_sms_template,
)
from app.services.wallet_service import WalletService
from app.utils.dependencies import get_current_user
from app.utils.money import format_inr

router = APIRouter()


async def _get_contact_for_user(contact_id: Any, current_user: User) -> Contact:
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


def _sms_body(
    kind: str, entry: LedgerEntry, contact: Contact, user: User, amount: float = 0.0
) -> str:
    return render_sms(
        user.sms_templates.get(kind) or DEFAULT_SMS_TEMPLATES[kind],
        contact=contact.name,
        user=user.name,
        amount=format_inr(amount or entry.amount),
        remaining=format_inr(entry.remaining_amount),
        date=entry.date.strftime("%d %b %Y"),
        reason=f" Reason: {entry.reason}." if entry.reason else "",
        due=f" (due {entry.due_date.strftime('%d %b %Y')})" if entry.due_date else "",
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


async def _send_auto_sms(user: User, entry: LedgerEntry, contact: Contact, body: str) -> None:
    """Background send, then tell the user how it went (PRD: SMS sent confirmation)."""
    result = await _send_entry_sms(entry, contact, body, "auto")
    if not result.get("ok"):
        await send_notification_safely(
            user,
            type="sms_failed",
            title="SMS not sent",
            body=f"The SMS to {contact.name} could not be sent. You can retry from the ledger.",
            payload={"contact_id": str(contact.id), "entry_id": str(entry.id)},
        )
    elif user.notification_preferences.sms_delivery:
        await send_notification_safely(
            user,
            type="sms_sent",
            title="SMS sent",
            body=f"{contact.name} has been notified by SMS.",
            payload={"contact_id": str(contact.id), "entry_id": str(entry.id)},
        )


def _queue_auto_sms(
    send_sms: bool, background_tasks: BackgroundTasks, user: User,
    entry: LedgerEntry, contact: Contact, body: str,
) -> None:
    # ``send_sms`` lets the user skip one message; ``auto_sms`` switches a contact off.
    if send_sms and contact.auto_sms:
        background_tasks.add_task(_send_auto_sms, user, entry, contact, body)


async def _apply_contact_balance_delta(contact: Contact, delta: float) -> None:
    # $inc, so two entries saved at once can't overwrite each other's change.
    await Contact.get_pymongo_collection().update_one(
        {"_id": contact.id}, {"$inc": {"net_balance": delta}}
    )
    contact.net_balance += delta


def _balance_effect(direction: LedgerDirection, amount: float) -> float:
    """Contact net balance: positive means they owe you."""
    return amount if direction == LedgerDirection.LENT else -amount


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


@router.get("/sms-templates")
async def get_sms_templates(current_user: User = Depends(get_current_user)) -> Any:
    """The texts used for each kind of SMS, and the placeholders they may contain."""
    return {
        "templates": {**DEFAULT_SMS_TEMPLATES, **current_user.sms_templates},
        "defaults": DEFAULT_SMS_TEMPLATES,
        "placeholders": SMS_PLACEHOLDERS,
    }


@router.put("/sms-templates")
async def update_sms_templates(
    req: SmsTemplatesUpdate,
    current_user: User = Depends(get_current_user),
) -> Any:
    for kind, text in req.templates.items():
        if kind not in DEFAULT_SMS_TEMPLATES:
            raise HTTPException(status_code=422, detail=f"Unknown SMS kind: {kind}")
        if text.strip():
            problem = validate_sms_template(text)
            if problem:
                raise HTTPException(status_code=422, detail=problem)
            current_user.sms_templates[kind] = text.strip()
        else:
            current_user.sms_templates.pop(kind, None)
    await current_user.save()
    return {"templates": {**DEFAULT_SMS_TEMPLATES, **current_user.sms_templates}}


@router.get("")
async def list_entries(
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=20, ge=1, le=1000),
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

    entries = await LedgerEntry.find(query).sort("-date").skip(skip).limit(limit).to_list()

    contacts = {}
    if entries:
        contact_docs = await Contact.find(
            {
                "_id": {"$in": [entry.contact_id for entry in entries]},
                "user_id": current_user.id,
            }
        ).to_list()
        contacts = {contact.id: contact for contact in contact_docs}

    return [serialize_ledger_entry(entry, contact=contacts.get(entry.contact_id)) for entry in entries]


@router.post("", status_code=status.HTTP_201_CREATED)
async def add_entry(
    req: LedgerEntryCreate,
    background_tasks: BackgroundTasks,
    send_sms: bool = Query(default=True),
    current_user: User = Depends(get_current_user),
) -> Any:
    """Record money lent (debits the wallet) or borrowed (credits it only if asked)."""
    contact = await _get_contact_for_user(req.contact_id, current_user)
    borrowed_into_wallet = req.direction == LedgerDirection.BORROWED and req.add_to_wallet
    moves_money = req.direction == LedgerDirection.LENT or borrowed_into_wallet
    # Checked before anything is saved, so a wrong wallet id leaves no half-made entry.
    wallet = await WalletService.resolve_wallet(current_user.id, req.wallet_id) if moves_money else None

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
        added_to_wallet=borrowed_into_wallet,
        wallet_id=wallet.id if wallet else None,
    )
    await entry.insert()
    await _apply_contact_balance_delta(contact, _balance_effect(req.direction, req.amount))

    if moves_money:
        if wallet:
            lent = req.direction == LedgerDirection.LENT
            await WalletService.create_transaction(
                user_id=str(current_user.id),
                wallet_id=str(wallet.id),
                amount=req.amount,
                txn_type=WalletTransactionType.DEBIT if lent else WalletTransactionType.CREDIT,
                source=WalletTransactionSource.LENT if lent else WalletTransactionSource.BORROWED,
                reference_id=str(entry.id),
                description=f"Lent to {contact.name}" if lent else f"Borrowed from {contact.name}",
                date=req.date,
            )
            if lent:
                background_tasks.add_task(check_low_balance, current_user, wallet.id)

    _queue_auto_sms(
        send_sms, background_tasks, current_user, entry, contact,
        _sms_body(entry.direction.value, entry, contact, current_user),
    )
    return serialize_ledger_entry(entry, contact=contact)


@router.put("/{entry_id}")
async def update_entry(
    entry_id: str,
    req: LedgerEntryUpdate,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Edit an entry. A new amount also corrects the contact balance and the wallet."""
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(entry.contact_id, current_user)

    if req.reason is not None:
        entry.reason = req.reason
    if req.due_date is not None:
        entry.due_date = req.due_date
    if req.date is not None:
        entry.date = req.date

    delta = 0.0
    if req.amount is not None and req.amount != entry.amount:
        settled = entry.amount - entry.remaining_amount
        if req.amount < settled:
            raise HTTPException(
                status_code=422,
                detail=f"Amount can't be below the ₹{format_inr(settled)} already settled.",
            )
        delta = req.amount - entry.amount
        entry.amount = req.amount
        entry.remaining_amount = req.amount - settled
        if entry.remaining_amount == 0:
            entry.status = LedgerStatus.SETTLED
        else:
            entry.status = LedgerStatus.PARTIALLY_SETTLED if settled else LedgerStatus.PENDING

    entry.updated_at = datetime.now(timezone.utc)
    await entry.save()

    if delta:
        await _apply_contact_balance_delta(contact, _balance_effect(entry.direction, delta))

    original_source = (
        WalletTransactionSource.LENT
        if entry.direction == LedgerDirection.LENT
        else WalletTransactionSource.BORROWED
    )
    txn = await WalletTransaction.find_one(
        WalletTransaction.reference_id == entry.id,
        WalletTransaction.source == original_source,
    )
    if txn:
        txn.amount = entry.amount
        txn.date = entry.date
        await txn.save()

    return serialize_ledger_entry(entry, contact=contact)


@router.post("/{entry_id}/settle")
async def settle_entry(
    entry_id: str,
    req: SettlementCreate,
    background_tasks: BackgroundTasks,
    send_sms: bool = Query(default=True),
    current_user: User = Depends(get_current_user),
) -> Any:
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(entry.contact_id, current_user)

    if req.amount > entry.remaining_amount:
        raise HTTPException(
            status_code=422,
            detail="Settlement amount cannot exceed remaining balance.",
        )

    lent = entry.direction == LedgerDirection.LENT
    wallet_tx_id = None
    if lent or entry.added_to_wallet:
        wallet = None
        if req.wallet_id:
            wallet = await WalletService.resolve_wallet(current_user.id, req.wallet_id)
        elif entry.wallet_id:
            wallet = await Wallet.get(entry.wallet_id)  # may have been deleted since
        if not wallet or wallet.user_id != current_user.id:
            wallet = await WalletService.default_wallet(current_user.id)
        if wallet:
            wallet_tx = await WalletService.create_transaction(
                user_id=str(current_user.id),
                wallet_id=str(wallet.id),
                amount=req.amount,
                txn_type=WalletTransactionType.CREDIT if lent else WalletTransactionType.DEBIT,
                source=(
                    WalletTransactionSource.REPAYMENT_RECEIVED
                    if lent
                    else WalletTransactionSource.REPAYMENT_PAID
                ),
                reference_id=str(entry.id),
                description=f"Repayment from {contact.name}" if lent else f"Repaid {contact.name}",
                date=req.date,
            )
            wallet_tx_id = wallet_tx.id
            if not lent:
                background_tasks.add_task(check_low_balance, current_user, wallet.id)

    entry.settlements.append(
        Settlement(amount=req.amount, date=req.date, note=req.note, wallet_tx_id=wallet_tx_id)
    )
    entry.remaining_amount = max(entry.remaining_amount - req.amount, 0.0)
    entry.status = (
        LedgerStatus.SETTLED if entry.remaining_amount == 0 else LedgerStatus.PARTIALLY_SETTLED
    )
    entry.updated_at = datetime.now(timezone.utc)

    await _apply_contact_balance_delta(contact, -_balance_effect(entry.direction, req.amount))
    await entry.save()

    _queue_auto_sms(
        send_sms, background_tasks, current_user, entry, contact,
        _sms_body("settlement", entry, contact, current_user, amount=req.amount),
    )
    if current_user.notification_preferences.settlement:
        schedule_notification(
            background_tasks,
            user=current_user,
            type="settlement",
            title="Settlement recorded",
            body=(
                f"₹{format_inr(req.amount)} settled with {contact.name}. "
                f"Remaining: ₹{format_inr(entry.remaining_amount)}."
            ),
            payload={"contact_id": str(contact.id), "entry_id": str(entry.id)},
        )
    return serialize_ledger_entry(entry, contact=contact)


@router.post("/{entry_id}/sms")
async def send_entry_sms(
    entry_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Manually send a reminder SMS for an outstanding entry."""
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(entry.contact_id, current_user)
    if entry.status == LedgerStatus.SETTLED:
        raise HTTPException(status_code=422, detail="Entry is already settled.")

    body = _sms_body(f"reminder_{entry.direction.value}", entry, contact, current_user)
    result = await _send_entry_sms(entry, contact, body, "manual")
    if not result.get("ok"):
        raise HTTPException(status_code=502, detail="SMS could not be sent. Please try again.")
    return serialize_ledger_entry(entry, contact=contact)


@router.delete("/{entry_id}")
async def delete_entry(
    entry_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Delete an entry and undo its effect on the contact balance and wallet."""
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(entry.contact_id, current_user)

    await _apply_contact_balance_delta(
        contact, -_balance_effect(entry.direction, entry.remaining_amount)
    )
    await WalletTransaction.find(
        WalletTransaction.user_id == current_user.id,
        WalletTransaction.reference_id == entry.id,
    ).delete()
    await entry.delete()
    return {"message": "Ledger entry deleted."}
