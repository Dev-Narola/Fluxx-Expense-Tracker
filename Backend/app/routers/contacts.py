"""Contacts router — CRUD for borrow/lend contacts."""
from datetime import datetime, timezone
import logging
from typing import Any, List, Optional

from fastapi import (
    APIRouter, BackgroundTasks, Depends, File, Form, HTTPException, Query, UploadFile, status,
)
from pydantic import BaseModel, Field

from app.core.mongo_utils import safe_aggregate
from app.models.contact import Contact
from app.models.ledger_entry import LedgerEntry
from app.models.user import User
from app.schemas.ledger import serialize_contact, serialize_ledger_entry
from app.background.notification_tasks import schedule_notification
from app.services import ledger_service
from app.services.cloudinary_service import CloudinaryService
from app.utils.dependencies import get_current_user
from app.utils.phone import normalize_phone

logger = logging.getLogger(__name__)

router = APIRouter()

def _normalize_phone(phone: str, country: str = "IN") -> str:
    normalized = normalize_phone(phone, country)
    if not normalized:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Enter a valid phone number. Add the country code (like +44) if it's from another country.",
        )
    return normalized


async def _get_own_contact(contact_id: str, user: User) -> Contact:
    contact = await Contact.get(contact_id)
    if not contact or contact.user_id != user.id:
        raise HTTPException(status_code=404, detail="Contact not found.")
    return contact


async def _serialize(contact: Contact, user: User, last_entry: Optional[LedgerEntry] = None) -> dict:
    extras = await ledger_service.contact_extras([contact], user)
    return {**serialize_contact(contact, last_entry=last_entry), **extras.get(contact.id, {})}


class ImportedContact(BaseModel):
    name: str = Field(max_length=100)
    phone: str = Field(max_length=30)


class ContactsImport(BaseModel):
    contacts: List[ImportedContact] = Field(max_length=500)


@router.get("")
async def list_contacts(
    search: Optional[str] = Query(default=None),
    current_user: User = Depends(get_current_user),
) -> Any:
    filters = {"user_id": current_user.id}
    contacts = await Contact.find(filters).sort("-net_balance").to_list()

    if search:
        needle = search.strip().lower()
        contacts = [
            contact
            for contact in contacts
            if needle in contact.name.lower() or needle in contact.phone.lower()
        ]

    if not contacts:
        return []

    # Resolve "last entry per contact" in a SINGLE aggregation — the previous
    # version ran N+1 queries (one LedgerEntry.find per contact).
    contact_ids = [contact.id for contact in contacts]
    pipeline = [
        {
            "$match": {
                "user_id": current_user.id,
                "contact_id": {"$in": contact_ids},
            }
        },
        {"$sort": {"date": -1}},
        {
            "$group": {
                "_id": "$contact_id",
                "doc": {"$first": "$$ROOT"},
            }
        },
    ]
    rows = await safe_aggregate(LedgerEntry.get_pymongo_collection(), pipeline)
    last_entry_by_contact = {row["_id"]: LedgerEntry.model_validate(row["doc"]) for row in rows}

    extras = await ledger_service.contact_extras(contacts, current_user)
    return [
        {
            **serialize_contact(contact, last_entry=last_entry_by_contact.get(contact.id)),
            **extras.get(contact.id, {}),
        }
        for contact in contacts
    ]


@router.post("/import")
async def import_contacts(
    req: ContactsImport,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Add contacts picked from the phone. Bad numbers and ones already saved are skipped."""
    existing = await Contact.find(Contact.user_id == current_user.id).to_list()
    known_phones = {contact.phone for contact in existing}

    created: list[Contact] = []
    invalid = duplicates = 0
    for item in req.contacts:
        try:
            phone = _normalize_phone(item.phone, current_user.country)
        except HTTPException:
            invalid += 1
            continue
        if phone in known_phones or not item.name.strip():
            duplicates += 1
            continue
        known_phones.add(phone)
        contact = Contact(user_id=current_user.id, name=item.name.strip(), phone=phone)
        await contact.insert()
        created.append(contact)

    return {
        "created": [serialize_contact(contact) for contact in created],
        "skipped_invalid": invalid,
        "skipped_duplicate": duplicates,
    }


@router.post("")
async def add_contact(
    name: str = Form(...),
    phone: str = Form(...),
    auto_sms: bool = Form(default=True),
    photo_url: Optional[str] = Form(default=None),
    photo: Optional[UploadFile] = File(default=None),
    current_user: User = Depends(get_current_user),
) -> Any:
    if not name.strip():
        raise HTTPException(status_code=422, detail="Name is required.")

    normalized_phone = _normalize_phone(phone, current_user.country)
    duplicate = await Contact.find_one(
        Contact.user_id == current_user.id,
        Contact.phone == normalized_phone,
    )
    if duplicate:
        raise HTTPException(status_code=409, detail="Contact already exists.")

    contact = Contact(
        user_id=current_user.id,
        name=name.strip(),
        phone=normalized_phone,
        photo_url=photo_url,
        auto_sms=auto_sms,
    )
    await contact.insert()

    if photo is not None:
        upload_result = await CloudinaryService.upload_contact_photo(
            file=photo,
            user_id=str(current_user.id),
            contact_id=str(contact.id),
        )
        contact.photo_url = upload_result["secure_url"]
        await contact.save()

    return await _serialize(contact, current_user)


@router.put("/{contact_id}")
async def update_contact(
    contact_id: str,
    name: Optional[str] = Form(default=None),
    phone: Optional[str] = Form(default=None),
    auto_sms: Optional[bool] = Form(default=None),
    photo_url: Optional[str] = Form(default=None),
    photo: Optional[UploadFile] = File(default=None),
    current_user: User = Depends(get_current_user),
) -> Any:
    contact = await Contact.get(contact_id)
    if not contact or contact.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Contact not found.")

    if name is not None and name.strip():
        contact.name = name.strip()

    if phone is not None and phone.strip():
        normalized_phone = _normalize_phone(phone, current_user.country)
        duplicate = await Contact.find_one(
            Contact.user_id == current_user.id,
            Contact.phone == normalized_phone,
        )
        if duplicate and duplicate.id != contact.id:
            raise HTTPException(status_code=409, detail="Contact already exists.")
        contact.phone = normalized_phone

    if auto_sms is not None:
        contact.auto_sms = auto_sms

    if photo_url is not None:
        contact.photo_url = photo_url or None

    if photo is not None:
        upload_result = await CloudinaryService.upload_contact_photo(
            file=photo,
            user_id=str(current_user.id),
            contact_id=str(contact.id),
        )
        contact.photo_url = upload_result["secure_url"]

    await contact.save()
    last_entry = (
        await LedgerEntry.find(
            LedgerEntry.user_id == current_user.id,
            LedgerEntry.contact_id == contact.id,
        )
        .sort("-date")
        .first_or_none()
    )
    return await _serialize(contact, current_user, last_entry=last_entry)


@router.delete("/{contact_id}")
async def delete_contact(
    contact_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    contact = await _get_own_contact(contact_id, current_user)
    # The friend keeps their copies, as ordinary entries.
    await ledger_service.unlink_contact(contact)

    entries = await LedgerEntry.find(
        LedgerEntry.user_id == current_user.id,
        LedgerEntry.contact_id == contact.id,
    ).to_list()
    for entry in entries:
        await entry.delete()

    await contact.delete()
    return {"message": "Contact deleted successfully."}


@router.get("/{contact_id}/ledger")
async def contact_ledger(
    contact_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    contact = await Contact.get(contact_id)
    if not contact or contact.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Contact not found.")

    entries = await LedgerEntry.find(
        LedgerEntry.user_id == current_user.id,
        LedgerEntry.contact_id == contact.id,
    ).sort("-date").to_list()

    total_lent = sum(entry.amount for entry in entries if entry.direction.value == "lent")
    total_borrowed = sum(
        entry.amount for entry in entries if entry.direction.value == "borrowed"
    )
    total_settled = sum(
        settlement.amount
        for entry in entries
        for settlement in entry.settlements
    )
    pending_count = sum(1 for entry in entries if entry.status.value != "settled")
    sms_count = sum(len(entry.sms_log) for entry in entries)

    return {
        "contact": await _serialize(contact, current_user, last_entry=entries[0] if entries else None),
        "summary": {
            "net_balance": contact.net_balance,
            "total_lent": total_lent,
            "total_borrowed": total_borrowed,
            "total_settled": total_settled,
            "pending_count": pending_count,
            "sms_count": sms_count,
            "entry_count": len(entries),
            "updated_at": datetime.now(timezone.utc).isoformat(),
        },
        "entries": [serialize_ledger_entry(entry) for entry in entries],
    }


@router.post("/{contact_id}/link")
async def link_contact(
    contact_id: str,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Share this contact's ledger with the Flux account that has their number.
    Both people then see, and can change, the same entries."""
    contact = await _get_own_contact(contact_id, current_user)
    if contact.linked_user_id:
        raise HTTPException(status_code=409, detail="Already linked.")
    friend, theirs, shared = await ledger_service.link_contact(contact, current_user)
    schedule_notification(
        background_tasks, user=friend, type="ledger_linked", title="Shared borrow & lend",
        body=f"{current_user.name} linked their borrow & lend with you. "
        f"{shared} {'entry is' if shared == 1 else 'entries are'} now shared.",
        payload={"contact_id": str(theirs.id)},
    )
    return await _serialize(contact, current_user)


@router.delete("/{contact_id}/link")
async def unlink_contact(
    contact_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Stop sharing. Both people keep the entries they have."""
    contact = await _get_own_contact(contact_id, current_user)
    await ledger_service.unlink_contact(contact)
    return await _serialize(contact, current_user)
