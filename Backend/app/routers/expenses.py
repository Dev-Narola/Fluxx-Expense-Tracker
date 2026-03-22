"""Expenses router — CRUD, bill upload, soft delete, restore."""
from fastapi import APIRouter

router = APIRouter()


@router.get("")
async def list_expenses():
    """List expenses (filter: from, to, category, payment_method, search)."""
    pass


@router.post("")
async def create_expense():
    """Create expense."""
    pass


@router.get("/deleted")
async def list_deleted():
    """List soft-deleted expenses (last 30 days)."""
    pass


@router.get("/{expense_id}")
async def get_expense(expense_id: str):
    """Get single expense."""
    pass


@router.put("/{expense_id}")
async def update_expense(expense_id: str):
    """Update expense."""
    pass


@router.delete("/{expense_id}")
async def delete_expense(expense_id: str):
    """Soft delete expense."""
    pass


@router.post("/{expense_id}/bill")
async def upload_bill(expense_id: str):
    """Upload bill image."""
    pass


@router.delete("/{expense_id}/bill")
async def remove_bill(expense_id: str):
    """Remove bill image."""
    pass


@router.post("/{expense_id}/restore")
async def restore_expense(expense_id: str):
    """Restore soft-deleted expense."""
    pass
