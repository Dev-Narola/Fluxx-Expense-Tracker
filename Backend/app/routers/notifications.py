"""Notifications router — preferences, FCM device tokens."""
from fastapi import APIRouter

router = APIRouter()


@router.get("/preferences")
async def get_preferences():
    """Get user notification settings."""
    pass


@router.put("/preferences")
async def update_preferences():
    """Update notification settings."""
    pass


@router.post("/device-token")
async def register_device_token():
    """Register FCM device token."""
    pass


@router.delete("/device-token")
async def remove_device_token():
    """Remove FCM device token on logout."""
    pass
