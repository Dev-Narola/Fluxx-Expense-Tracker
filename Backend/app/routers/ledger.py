"""Ledger router — borrow/lend entries, settlements, SMS."""
from datetime import datetime
from typing import Any, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.models.contact import Contact
from app.models.ledger_entry import LedgerDirection, LedgerEntry, LedgerStatus, Settlement, SmsLog
from app.models.user import User
from app.models.wallet import Wallet
from app.models.wallet_transaction import WalletTransactionSource, WalletTransactionType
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


def _serialize_ledger_entry(entry: LedgerEntry, contact: Optional[Contact] = None) -> dict:
    payload = {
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


async def _apply_contact_balance_delta(contact: Contact, delta: float) -> None:
    contact.net_balance += delta
    await contact.save()


def _build_entry_sms_message(
    current_user: User,
    contact: Contact,
    entry: LedgerEntry,
) -> str:
    verb = "lending" if entry.direction == LedgerDirection.LENT else "borrowing"
    counterparty = "to you" if entry.direction == LedgerDirection.LENT else "from you"
    reason = f" Reason: {entry.reason}." if entry.reason else ""
    return (
        f"Hi {contact.name}, {current_user.name} has recorded {verb} "
        f"Rs.{entry.amount:.0f} {counterparty} on {entry.date.strftime('%d %b %Y')}.{reason} - Flux App"
    )


def _build_settlement_sms_message(
    current_user: User,
    contact: Contact,
    entry: LedgerEntry,
    settlement: Settlement,
) -> str:
    return (
        f"Hi {contact.name}, {current_user.name} has recorded a repayment of "
        f"Rs.{settlement.amount:.0f}. Remaining balance: Rs.{entry.remaining_amount:.0f}. - Flux App"
    )


async def _log_sms(
    entry: LedgerEntry,
    phone: str,
    message: str,
    sms_type: str,
) -> SmsLog:
    sms_result = await TwilioService.send_sms(phone, message)
    sms_log = SmsLog(
        sent_at=sms_result["sent_at"],
        status=sms_result["status"],
        type=sms_type,
        twilio_sid=sms_result["twilio_sid"],
        message_preview=sms_result["message_preview"],
    )
    entry.sms_log.append(sms_log)
    return sms_log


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
        "updated_at": datetime.utcnow().isoformat(),
    }


@router.get("")
async def list_entries(
    skip: int = 0,
    limit: int = 20,
    contact_id: Optional[str] = Query(default=None),
    status_filter: Optional[LedgerStatus] = Query(default=None, alias="status"),
    current_user: User = Depends(get_current_user),
) -> Any:
    query = {"user_id": current_user.id}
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
    send_sms: bool = Query(default=True),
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

    if send_sms:
        await _log_sms(
            entry,
            phone=contact.phone,
            message=_build_entry_sms_message(current_user, contact, entry),
            sms_type="auto",
        )
        await entry.save()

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

    entry.updated_at = datetime.utcnow()
    await entry.save()
    return _serialize_ledger_entry(entry, contact=contact)


@router.post("/{entry_id}/settle")
async def settle_entry(
    entry_id: str,
    req: SettlementCreate,
    send_sms: bool = Query(default=True),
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
    entry.updated_at = datetime.utcnow()

    balance_delta = -req.amount if entry.direction == LedgerDirection.LENT else req.amount
    await _apply_contact_balance_delta(contact, balance_delta)

    if send_sms:
        await _log_sms(
            entry,
            phone=contact.phone,
            message=_build_settlement_sms_message(current_user, contact, entry, settlement),
            sms_type="auto",
        )

    await entry.save()
    return _serialize_ledger_entry(entry, contact=contact)


@router.post("/{entry_id}/sms")
async def send_sms(
    entry_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(str(entry.contact_id), current_user)

    if entry.settlements:
        latest_settlement = entry.settlements[-1]
        message = _build_settlement_sms_message(
            current_user,
            contact,
            entry,
            latest_settlement,
        )
    else:
        message = _build_entry_sms_message(current_user, contact, entry)

    sms_log = await _log_sms(
        entry,
        phone=contact.phone,
        message=message,
        sms_type="manual",
    )
    entry.updated_at = datetime.utcnow()
    await entry.save()

    return {
        "message": "SMS processed.",
        "sms_log": {
            "sent_at": sms_log.sent_at.isoformat(),
            "status": sms_log.status,
            "type": sms_log.type,
            "twilio_sid": sms_log.twilio_sid,
            "message_preview": sms_log.message_preview,
        },
    }
