"""Ledger router — borrow/lend entries, settlements, SMS."""
import re
from datetime import datetime, timezone
from typing import Any, Optional

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Query, status

from app.background.notification_tasks import schedule_notification, send_notification_safely
from app.models.contact import Contact
from app.models.ledger_entry import LedgerDirection, LedgerEntry, LedgerStatus, SmsLog
from app.models.user import User
from app.models.wallet_transaction import WalletTransactionSource, WalletTransactionType
from app.schemas.ledger import (
    LedgerEntryCreate, LedgerEntryUpdate, SettlementCreate, SmsTemplatesUpdate,
    serialize_ledger_entry,
)
from app.services import ledger_service
from app.services.alert_service import check_low_balance
from app.services.ledger_service import apply_contact_balance_delta, balance_effect
from app.services import plan_service
from app.services.twilio_service import (
    DEFAULT_SMS_TEMPLATES, SMS_PLACEHOLDERS, TwilioService, render_sms, server_can_text,
    strip_old_currency, validate_sms_template,
)
from app.services.wallet_service import WalletService
from app.utils.dependencies import get_current_user
from app.utils.phone import normalize_phone
from app.utils.money import money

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


def _e164(phone: str, user: User) -> str:
    return normalize_phone(phone, user.country) or "+" + re.sub(r"\D", "", phone)


def _sms_body(
    kind: str, entry: LedgerEntry, contact: Contact, user: User, amount: float = 0.0
) -> str:
    return render_sms(
        strip_old_currency(user.sms_templates.get(kind) or DEFAULT_SMS_TEMPLATES[kind]),
        contact=contact.name,
        user=user.name,
        amount=money(amount or entry.amount, user.currency),
        remaining=money(entry.remaining_amount, user.currency),
        date=entry.date.strftime("%d %b %Y"),
        reason=f" Reason: {entry.reason}." if entry.reason else "",
        due=f" (due {entry.due_date.strftime('%d %b %Y')})" if entry.due_date else "",
    )


async def _send_entry_sms(
    entry: LedgerEntry, contact: Contact, body: str, kind: str, user: User
) -> dict[str, Any]:
    """Send via Twilio and append the outcome to the entry's SMS log."""
    result = await TwilioService.send_sms(to_phone=_e164(contact.phone, user), body=body)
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
    result = await _send_entry_sms(entry, contact, body, "auto", user)
    if not result.get("ok"):
        await plan_service.give_back(user.id, "sms")
        await send_notification_safely(
            user,
            type="sms_failed",
            title="SMS not sent",
            body=f"The SMS to {contact.name} couldn't be sent. Tap to send it from your phone.",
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


async def _queue_auto_sms(
    send_sms: bool, background_tasks: BackgroundTasks, user: User,
    entry: LedgerEntry, contact: Contact, body: str,
) -> dict[str, Any]:
    """Texts the contact from Flux's number when it can. When it can't (no SMS service for
    that country, or the free month's SMS are used up) the app gets the text to send from
    the user's own phone, so the contact is still told."""
    # ``send_sms`` lets the user skip one message; ``auto_sms`` switches a contact off.
    if not (send_sms and contact.auto_sms):
        return {"status": "skipped"}
    phone = _e164(contact.phone, user)
    from_phone = {"status": "send_from_phone", "phone": phone, "body": body}
    if not server_can_text(phone):
        return {**from_phone, "reason": "unavailable"}
    if not await plan_service.use_allowance(user, "sms"):
        return {**from_phone, "reason": "limit_reached"}
    background_tasks.add_task(_send_auto_sms, user, entry, contact, body)
    return {"status": "queued"}


def _tell_friend(
    background_tasks: BackgroundTasks, friend: User, contact: Contact, title: str, body: str,
) -> None:
    """Push to the other person of a shared ledger; ``contact`` is their contact for the actor."""
    schedule_notification(
        background_tasks, user=friend, type="ledger_shared", title=title, body=body,
        payload={"contact_id": str(contact.id)},
    )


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
    await apply_contact_balance_delta(contact, balance_effect(req.direction, req.amount))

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

    pair = await ledger_service.linked_pair(contact)
    if pair:
        # They use Flux too: their copy and a push replace the SMS.
        friend, theirs = pair
        await ledger_service.mirror_entry(entry, theirs)
        what = (
            f"lent you {money(entry.amount, current_user.currency)}"
            if entry.direction == LedgerDirection.LENT
            else f"borrowed {money(entry.amount, current_user.currency)} from you"
        )
        _tell_friend(
            background_tasks, friend, theirs, "Borrow & lend",
            f"{current_user.name} recorded that they {what}.",
        )
        sms = {"status": "linked"}
    else:
        sms = await _queue_auto_sms(
            send_sms, background_tasks, current_user, entry, contact,
            _sms_body(entry.direction.value, entry, contact, current_user),
        )
    return {**serialize_ledger_entry(entry, contact=contact), "sms": sms}


@router.put("/{entry_id}")
async def update_entry(
    entry_id: str,
    req: LedgerEntryUpdate,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Edit an entry (and the friend's copy). A new amount also corrects balances and the wallet."""
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(entry.contact_id, current_user)
    changes = dict(amount=req.amount, date=req.date, due_date=req.due_date, reason=req.reason)
    await ledger_service.apply_update(entry, contact, **changes)

    sibling = await ledger_service.sibling_of(entry)
    if sibling:
        theirs_entry, theirs = sibling
        await ledger_service.apply_update(theirs_entry, theirs, **changes)
        friend = await User.get(theirs_entry.user_id)
        if friend:
            _tell_friend(
                background_tasks, friend, theirs, "Borrow & lend",
                f"{current_user.name} edited an entry: now {money(entry.amount, current_user.currency)}.",
            )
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

    wallet = await ledger_service.apply_settlement(
        entry, contact, amount=req.amount, date=req.date, note=req.note, wallet_id=req.wallet_id,
    )
    if wallet and entry.direction == LedgerDirection.BORROWED:
        background_tasks.add_task(check_low_balance, current_user, wallet.id)

    sibling = await ledger_service.sibling_of(entry)
    if sibling:
        theirs_entry, theirs = sibling
        amount = min(req.amount, theirs_entry.remaining_amount)
        if amount > 0:
            await ledger_service.apply_settlement(
                theirs_entry, theirs, amount=amount, date=req.date, note=req.note,
            )
        friend = await User.get(theirs_entry.user_id)
        if friend:
            _tell_friend(
                background_tasks, friend, theirs, "Repayment recorded",
                f"{current_user.name} recorded a {money(req.amount, current_user.currency)} repayment. "
                f"Remaining: {money(entry.remaining_amount, current_user.currency)}.",
            )

    sms: dict[str, Any] = {"status": "linked"}
    if not sibling:
        sms = await _queue_auto_sms(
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
                f"{money(req.amount, current_user.currency)} settled with {contact.name}. "
                f"Remaining: {money(entry.remaining_amount, current_user.currency)}."
            ),
            payload={"contact_id": str(contact.id), "entry_id": str(entry.id)},
        )
    return {**serialize_ledger_entry(entry, contact=contact), "sms": sms}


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
    phone = _e164(contact.phone, current_user)

    def from_phone(status_code: int, code: str, message: str) -> HTTPException:
        # The app offers to send the same text from the user's own phone.
        return HTTPException(
            status_code=status_code,
            detail={"code": code, "message": message, "phone": phone, "body": body},
        )

    if not server_can_text(phone):
        raise from_phone(409, "send_from_phone", "Flux can't text this number. Send the reminder from your phone.")
    if not await plan_service.use_allowance(current_user, "sms"):
        raise from_phone(
            402, "limit_reached",
            f"You've used this month's {plan_service.limit_for('sms')} free Flux SMS. Send it from your "
            "phone, or get Flux Pro for unlimited SMS.",
        )
    result = await _send_entry_sms(entry, contact, body, "manual", current_user)
    if not result.get("ok"):
        await plan_service.give_back(current_user.id, "sms")
        raise from_phone(502, "send_failed", "The SMS couldn't be sent. Send it from your phone instead.")
    return serialize_ledger_entry(entry, contact=contact)


@router.delete("/{entry_id}")
async def delete_entry(
    entry_id: str,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Delete an entry (and the friend's copy) and undo its effect on balances and wallets."""
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(entry.contact_id, current_user)
    sibling = await ledger_service.sibling_of(entry)
    await ledger_service.remove_entry(entry, contact)
    if sibling:
        theirs_entry, theirs = sibling
        await ledger_service.remove_entry(theirs_entry, theirs)
        friend = await User.get(theirs_entry.user_id)
        if friend:
            _tell_friend(
                background_tasks, friend, theirs, "Borrow & lend",
                f"{current_user.name} deleted a {money(entry.amount, current_user.currency)} entry.",
            )
    return {"message": "Ledger entry deleted."}


@router.get("/{entry_id}/sms-text")
async def entry_sms_text(
    entry_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    """The message for this entry, for sending from the user's own phone."""
    entry = await _get_entry_for_user(entry_id, current_user)
    contact = await _get_contact_for_user(entry.contact_id, current_user)
    if entry.status == LedgerStatus.SETTLED and entry.settlements:
        body = _sms_body("settlement", entry, contact, current_user, amount=entry.settlements[-1].amount)
    elif entry.settlements:
        body = _sms_body(f"reminder_{entry.direction.value}", entry, contact, current_user)
    else:
        body = _sms_body(entry.direction.value, entry, contact, current_user)
    return {"phone": _e164(contact.phone, current_user), "body": body}
