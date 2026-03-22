"""Subscriptions router — CRUD, status change, upcoming, summary."""
from fastapi import APIRouter

router = APIRouter()


@router.get("")
async def list_subscriptions():
    """List all subscriptions."""
    pass


@router.post("")
async def create_subscription():
    """Create subscription."""
    pass


@router.get("/upcoming")
async def upcoming_subscriptions():
    """Subscriptions due in next 7 days."""
    pass


@router.get("/summary")
async def subscription_summary():
    """Monthly burn total, annual projection."""
    pass


@router.get("/{subscription_id}")
async def get_subscription(subscription_id: str):
    """Get single subscription."""
    pass


@router.put("/{subscription_id}")
async def update_subscription(subscription_id: str):
    """Update subscription."""
    pass


@router.delete("/{subscription_id}")
async def delete_subscription(subscription_id: str):
    """Delete subscription."""
    pass


@router.patch("/{subscription_id}/status")
async def change_status(subscription_id: str):
    """Change status (active/paused/cancelled)."""
    pass
