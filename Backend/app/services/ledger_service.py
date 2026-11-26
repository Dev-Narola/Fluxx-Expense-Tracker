"""Borrow/lend bookkeeping, and the shared ledger between two Flux users.

When the owner links a contact to the friend's Flux account, each of them keeps a
copy of every entry (same ``link_id``, opposite direction). A change made by either
person is applied to both copies, so both screens show the same thing. The friend's
copy never moves their wallet: they didn't choose one.
"""
from __future__ import annotations

from datetime import datetime, timezone
from typing import Any, Dict, Iterable, Optional, Tuple

from beanie import PydanticObjectId
from fastapi import HTTPException

from app.models.contact import Contact
from app.models.ledger_entry import LedgerDirection, LedgerEntry, LedgerStatus, Settlement
from app.models.user import User
from app.models.wallet import Wallet
from app.models.wallet_transaction import (
    WalletTransaction, WalletTransactionSource, WalletTransactionType,
)
from app.services.wallet_service import WalletService
from app.utils.money import format_inr
from app.utils.phone import mask_email, normalize_indian_phone

FLIP = {LedgerDirection.LENT: LedgerDirection.BORROWED, LedgerDirection.BORROWED: LedgerDirection.LENT}


def balance_effect(direction: LedgerDirection, amount: float) -> float:
    """Contact net balance: positive means they owe you."""
    return amount if direction == LedgerDirection.LENT else -amount


async def apply_contact_balance_delta(contact: Contact, delta: float) -> None:
    # $inc, so two entries saved at once can't overwrite each other's change.
    await Contact.get_pymongo_collection().update_one(
        {"_id": contact.id}, {"$inc": {"net_balance": delta}}
    )
    contact.net_balance += delta


def moves_money(entry: LedgerEntry) -> bool:
    """Lent money left a wallet; borrowed money only if it was added to one."""
    return (entry.direction == LedgerDirection.LENT and not entry.is_mirror) or entry.added_to_wallet


async def apply_update(
    entry: LedgerEntry,
    contact: Contact,
    *,
    amount: Optional[float] = None,
    date: Optional[datetime] = None,
    due_date: Optional[datetime] = None,
    reason: Optional[str] = None,
) -> None:
    """Edit an entry. A new amount also corrects the contact balance and the wallet."""
    if reason is not None:
        entry.reason = reason
    if due_date is not None:
        entry.due_date = due_date
    if date is not None:
        entry.date = date

    delta = 0.0
    if amount is not None and amount != entry.amount:
        settled = entry.amount - entry.remaining_amount
        if amount < settled:
            raise HTTPException(
                status_code=422,
                detail=f"Amount can't be below the ₹{format_inr(settled)} already settled.",
            )
        delta = amount - entry.amount
        entry.amount = amount
        entry.remaining_amount = amount - settled
        if entry.remaining_amount == 0:
            entry.status = LedgerStatus.SETTLED
        else:
            entry.status = LedgerStatus.PARTIALLY_SETTLED if settled else LedgerStatus.PENDING

    entry.updated_at = datetime.now(timezone.utc)
    await entry.save()

    if delta:
        await apply_contact_balance_delta(contact, balance_effect(entry.direction, delta))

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


async def apply_settlement(
    entry: LedgerEntry,
    contact: Contact,
    *,
    amount: float,
    date: datetime,
    note: Optional[str] = None,
    wallet_id: Any = None,
) -> Optional[Wallet]:
    """Record a repayment. Returns the wallet it moved, if any."""
    if amount > entry.remaining_amount:
        raise HTTPException(
            status_code=422,
            detail="Settlement amount cannot exceed remaining balance.",
        )

    lent = entry.direction == LedgerDirection.LENT
    wallet_tx_id = None
    wallet = None
    if moves_money(entry):
        if wallet_id:
            wallet = await WalletService.resolve_wallet(entry.user_id, wallet_id)
        elif entry.wallet_id:
            wallet = await Wallet.get(entry.wallet_id)  # may have been deleted since
        if not wallet or wallet.user_id != entry.user_id:
            wallet = await WalletService.default_wallet(entry.user_id)
        if wallet:
            wallet_tx = await WalletService.create_transaction(
                user_id=str(entry.user_id),
                wallet_id=str(wallet.id),
                amount=amount,
                txn_type=WalletTransactionType.CREDIT if lent else WalletTransactionType.DEBIT,
                source=(
                    WalletTransactionSource.REPAYMENT_RECEIVED
                    if lent
                    else WalletTransactionSource.REPAYMENT_PAID
                ),
                reference_id=str(entry.id),
                description=f"Repayment from {contact.name}" if lent else f"Repaid {contact.name}",
                date=date,
            )
            wallet_tx_id = wallet_tx.id

    entry.settlements.append(
        Settlement(amount=amount, date=date, note=note, wallet_tx_id=wallet_tx_id)
    )
    entry.remaining_amount = max(entry.remaining_amount - amount, 0.0)
    entry.status = (
        LedgerStatus.SETTLED if entry.remaining_amount == 0 else LedgerStatus.PARTIALLY_SETTLED
    )
    entry.updated_at = datetime.now(timezone.utc)

    await apply_contact_balance_delta(contact, -balance_effect(entry.direction, amount))
    await entry.save()
    return wallet


async def remove_entry(entry: LedgerEntry, contact: Contact) -> None:
    """Delete an entry and undo its effect on the contact balance and wallet."""
    await apply_contact_balance_delta(
        contact, -balance_effect(entry.direction, entry.remaining_amount)
    )
    await WalletTransaction.find(
        WalletTransaction.user_id == entry.user_id,
        WalletTransaction.reference_id == entry.id,
    ).delete()
    await entry.delete()


# ── Shared ledgers ─────────────────────────────────────────────────


async def find_flux_user(phone: Optional[str], exclude: PydanticObjectId) -> Optional[User]:
    key = normalize_indian_phone(phone)
    if not key:
        return None
    return await User.find_one({"phone": key, "_id": {"$ne": exclude}, "is_active": True})


async def linked_pair(contact: Contact) -> Optional[Tuple[User, Contact]]:
    """The friend's account and their contact for this contact's owner, when linked."""
    if not contact.linked_user_id:
        return None
    other = await User.get(contact.linked_user_id)
    theirs = await Contact.find_one(
        Contact.user_id == contact.linked_user_id, Contact.linked_user_id == contact.user_id
    )
    return (other, theirs) if other and theirs else None


async def sibling_of(entry: LedgerEntry) -> Optional[Tuple[LedgerEntry, Contact]]:
    """The friend's copy of this entry and their contact it sits under."""
    if not entry.link_id:
        return None
    other = await LedgerEntry.find_one({"link_id": entry.link_id, "_id": {"$ne": entry.id}})
    if not other:
        return None
    contact = await Contact.get(other.contact_id)
    return (other, contact) if contact else None


async def mirror_entry(entry: LedgerEntry, their_contact: Contact) -> LedgerEntry:
    """Give the friend their copy of an entry: same amounts, opposite direction."""
    link_id = entry.link_id or entry.id
    copy = LedgerEntry(
        user_id=their_contact.user_id,
        contact_id=their_contact.id,
        direction=FLIP[entry.direction],
        amount=entry.amount,
        date=entry.date,
        due_date=entry.due_date,
        reason=entry.reason,
        status=entry.status,
        remaining_amount=entry.remaining_amount,
        settlements=[Settlement(amount=s.amount, date=s.date, note=s.note) for s in entry.settlements],
        link_id=link_id,
        is_mirror=True,
    )
    await copy.insert()
    await apply_contact_balance_delta(their_contact, balance_effect(copy.direction, copy.remaining_amount))
    if entry.link_id != link_id:
        entry.link_id = link_id
        await LedgerEntry.get_pymongo_collection().update_one(
            {"_id": entry.id}, {"$set": {"link_id": link_id}}
        )
    return copy


async def link_contact(contact: Contact, me: User) -> Tuple[User, Contact, int]:
    """Link a contact to the Flux account with its number and share everything recorded so far.
    Returns the friend, their contact for me, and how many entries are now shared."""
    other = await find_flux_user(contact.phone, me.id)
    if not other:
        raise HTTPException(status_code=404, detail="No Flux account uses this number.")

    # Their contact for me: one already linked, one saved with my number, or a new one.
    my_phone = normalize_indian_phone(me.phone)
    theirs = await Contact.find_one(Contact.user_id == other.id, Contact.linked_user_id == me.id)
    if not theirs and my_phone:
        theirs = await Contact.find_one(Contact.user_id == other.id, Contact.phone == my_phone)
    if not theirs:
        theirs = Contact(user_id=other.id, name=me.name, phone=my_phone or "", photo_url=me.avatar_url)
        await theirs.insert()

    contact.linked_user_id = other.id
    contact.photo_url = contact.photo_url or other.avatar_url
    theirs.linked_user_id = me.id
    theirs.photo_url = theirs.photo_url or me.avatar_url
    await contact.save()
    await theirs.save()

    shared = 0
    for entry in await LedgerEntry.find(
        LedgerEntry.user_id == me.id, LedgerEntry.contact_id == contact.id, LedgerEntry.link_id == None  # noqa: E711
    ).to_list():
        await mirror_entry(entry, theirs)
        shared += 1
    for entry in await LedgerEntry.find(
        LedgerEntry.user_id == other.id, LedgerEntry.contact_id == theirs.id, LedgerEntry.link_id == None  # noqa: E711
    ).to_list():
        await mirror_entry(entry, contact)
        shared += 1
    return other, theirs, shared


async def unlink_contact(contact: Contact) -> Optional[Tuple[User, Contact]]:
    """Stop sharing. Both people keep their copies as ordinary entries."""
    pair = await linked_pair(contact)
    ids = [contact.id] + ([pair[1].id] if pair else [])
    await LedgerEntry.find({"contact_id": {"$in": ids}}).update({"$set": {"link_id": None}})
    await Contact.find({"_id": {"$in": ids}}).update({"$set": {"linked_user_id": None}})
    contact.linked_user_id = None
    return pair


async def contact_extras(contacts: Iterable[Contact], me: User) -> Dict[PydanticObjectId, Dict[str, Any]]:
    """Per contact: the linked friend, or a Flux account found for its number.
    Two queries, whatever the number of contacts."""
    contacts = list(contacts)
    linked_ids = {c.linked_user_id for c in contacts if c.linked_user_id}
    phones = {c.phone for c in contacts if not c.linked_user_id and c.phone}
    users = await User.find(
        {"$or": [{"_id": {"$in": list(linked_ids)}}, {"phone": {"$in": list(phones)}}], "is_active": True}
    ).to_list() if (linked_ids or phones) else []
    by_id = {u.id: u for u in users}
    by_phone = {u.phone: u for u in users if u.id != me.id}

    def card(user: User) -> Dict[str, Any]:
        # Enough to recognise the person. Anyone can type a number, so no photo before linking.
        return {"name": user.name, "email": mask_email(user.email)}

    extras: Dict[PydanticObjectId, Dict[str, Any]] = {}
    for contact in contacts:
        if contact.linked_user_id and contact.linked_user_id in by_id:
            extras[contact.id] = {"linked_user": card(by_id[contact.linked_user_id])}
        elif contact.phone in by_phone:
            extras[contact.id] = {"flux_match": card(by_phone[contact.phone])}
    return extras


async def contacts_saved_with(user: User) -> list[Contact]:
    """Other people's unlinked contacts that have this user's number (they may want to link)."""
    key = normalize_indian_phone(user.phone)
    if not key:
        return []
    return await Contact.find(
        {"phone": key, "user_id": {"$ne": user.id}, "linked_user_id": None}
    ).limit(50).to_list()


async def normalize_user_phones() -> int:
    """One-off tidy-up: older accounts saved phones as typed, which can't be matched."""
    fixed = 0
    async for user in User.find({"phone": {"$nin": [None, ""], "$not": {"$regex": r"^\+91\d{10}$"}}}):
        key = normalize_indian_phone(user.phone)
        if key:
            await User.get_pymongo_collection().update_one({"_id": user.id}, {"$set": {"phone": key}})
            fixed += 1
    return fixed
