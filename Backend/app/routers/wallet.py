"""Wallet router — balance, income, adjustments, history."""
from fastapi import APIRouter

router = APIRouter()


@router.get("")
async def get_wallet():
    """Get wallet summary (balance, income, expenses this month)."""
    pass


@router.post("/initial-balance")
async def set_initial_balance():
    """Set initial balance (onboarding only)."""
    pass


@router.put("/adjust")
async def adjust_balance():
    """Manual balance adjustment (PIN verified server-side)."""
    pass


@router.get("/transactions")
async def get_transactions():
    """Paginated wallet transaction history."""
    pass


@router.get("/history")
async def get_balance_history():
    """30-day daily balance snapshots."""
    pass


@router.post("/income")
async def add_income():
    """Add income entry."""
    pass


@router.put("/income/{income_id}")
async def update_income(income_id: str):
    """Edit income entry."""
    pass


@router.delete("/income/{income_id}")
async def delete_income(income_id: str):
    """Delete income entry."""
    pass
