"""Contacts router — CRUD for borrow/lend contacts."""
from datetime import datetime, timezone
import logging
import re
from typing import Any, Optional

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status

from app.models.contact import Contact
from app.models.ledger_entry import LedgerEntry
from app.models.user import User
from app.services.cloudinary_service import CloudinaryService
from app.utils.dependencies import get_current_user

logger = logging.getLogger(__name__)

router = APIRouter()

_INDIAN_PHONE_RE = re.compile(r"^(?:\+91)?[6-9]\d{9}$")


def _normalize_phone(phone: str) -> str:
    digits = re.sub(r"\D", "", phone)
    if len(digits) == 12 and digits.startswith("91"):
        digits = digits[2:]
    if not _INDIAN_PHONE_RE.match(digits):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Phone must be a valid Indian mobile number.",
        )
    return f"+91{digits}"


def _serialize_contact(contact: Contact, last_entry: Optional[LedgerEntry] = None) -> dict[str, Any]:
    payload: dict[str, Any] = {
        "_id": str(contact.id),
        "name": contact.name,
        "phone": contact.phone,
        "photo_url": contact.photo_url,
        "net_balance": contact.net_balance,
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


def _serialize_ledger_entry(entry: LedgerEntry) -> dict[str, Any]:
    return {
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
    cursor = LedgerEntry.get_pymongo_collection().aggregate(pipeline)
    last_entry_by_contact: dict[Any, LedgerEntry] = {}
    async for row in cursor:
        doc = row.get("doc")
        if not doc:
            continue
        # Beanie documents expect ObjectId in ``contact_id``; coerce defensively.
        if "_id" in doc and not isinstance(doc["_id"], type(contact_ids[0])):
            try:
                doc["_id"] = doc["_id"]
            except Exception:  # pragma: no cover — defensive
                continue
        last_entry_by_contact[row["_id"]] = LedgerEntry.model_validate(doc)

    return [
        _serialize_contact(contact, last_entry=last_entry_by_contact.get(contact.id))
        for contact in contacts
    ]


@router.post("")
async def add_contact(
    name: str = Form(...),
    phone: str = Form(...),
    photo_url: Optional[str] = Form(default=None),
    photo: Optional[UploadFile] = File(default=None),
    current_user: User = Depends(get_current_user),
) -> Any:
    if not name.strip():
        raise HTTPException(status_code=422, detail="Name is required.")

    normalized_phone = _normalize_phone(phone)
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

    return _serialize_contact(contact)


@router.put("/{contact_id}")
async def update_contact(
    contact_id: str,
    name: Optional[str] = Form(default=None),
    phone: Optional[str] = Form(default=None),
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
        normalized_phone = _normalize_phone(phone)
        duplicate = await Contact.find_one(
            Contact.user_id == current_user.id,
            Contact.phone == normalized_phone,
        )
        if duplicate and duplicate.id != contact.id:
            raise HTTPException(status_code=409, detail="Contact already exists.")
        contact.phone = normalized_phone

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
    return _serialize_contact(contact, last_entry=last_entry)


@router.delete("/{contact_id}")
async def delete_contact(
    contact_id: str,
    current_user: User = Depends(get_current_user),
) -> Any:
    contact = await Contact.get(contact_id)
    if not contact or contact.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Contact not found.")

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
        "contact": _serialize_contact(
            contact,
            last_entry=entries[0] if entries else None,
        ),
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
        "entries": [_serialize_ledger_entry(entry) for entry in entries],
    }
