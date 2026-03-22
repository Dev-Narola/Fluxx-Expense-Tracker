"""Ledger router — borrow/lend entries, settlements, SMS."""
from fastapi import APIRouter

router = APIRouter()


@router.get("")
async def list_entries():
    """All borrow/lend entries (paginated)."""
    pass


@router.post("")
async def add_entry():
    """Add borrow or lend entry."""
    pass


@router.get("/summary")
async def ledger_summary():
    """Net balance across all contacts."""
    pass


@router.put("/{entry_id}")
async def update_entry(entry_id: str):
    """Edit entry."""
    pass


@router.post("/{entry_id}/settle")
async def settle_entry(entry_id: str):
    """Record partial or full settlement."""
    pass


@router.post("/{entry_id}/sms")
async def send_sms(entry_id: str):
    """Manually send SMS for an entry."""
    pass
