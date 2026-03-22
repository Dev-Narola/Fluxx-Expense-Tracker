"""Contacts router — CRUD for borrow/lend contacts."""
from fastapi import APIRouter

router = APIRouter()


@router.get("")
async def list_contacts():
    """List contacts."""
    pass


@router.post("")
async def add_contact():
    """Add contact."""
    pass


@router.put("/{contact_id}")
async def update_contact(contact_id: str):
    """Update contact."""
    pass


@router.delete("/{contact_id}")
async def delete_contact(contact_id: str):
    """Delete contact (archive ledger entries)."""
    pass


@router.get("/{contact_id}/ledger")
async def contact_ledger(contact_id: str):
    """Full ledger for one contact."""
    pass
