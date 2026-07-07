"""Notifications router — preferences, FCM device tokens, and notification center history."""
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from typing import List

from app.utils.dependencies import get_current_user
from app.models.user import User, NotificationPreferences
from app.models.device_token import DeviceToken, Platform
from app.models.notification import Notification

router = APIRouter()

class DeviceTokenRequest(BaseModel):
    fcm_token: str
    device_id: str | None = None
    platform: Platform

@router.post("/device-token", status_code=200)
async def register_device_token(
    request: DeviceTokenRequest, 
    current_user: User = Depends(get_current_user)
):
    """Register or update an FCM device token."""
    token = await DeviceToken.find_one(
        DeviceToken.fcm_token == request.fcm_token
    )
    if token:
        token.user_id = str(current_user.id)
        token.device_id = request.device_id
        token.platform = request.platform
        token.is_active = True
        await token.save()
    else:
        token = DeviceToken(
            user_id=str(current_user.id),
            fcm_token=request.fcm_token,
            device_id=request.device_id,
            platform=request.platform,
            is_active=True
        )
        await token.insert()
        
    return {"message": "Device token registered successfully"}

@router.delete("/device-token", status_code=200)
async def remove_device_token(
    fcm_token: str = Query(...), 
    current_user: User = Depends(get_current_user)
):
    """Remove an FCM device token on logout."""
    token = await DeviceToken.find_one(
        DeviceToken.fcm_token == fcm_token,
        DeviceToken.user_id == str(current_user.id)
    )
    if token:
        token.is_active = False
        await token.save()
    return {"message": "Device token deactivated"}

@router.get("/preferences", response_model=NotificationPreferences)
async def get_preferences(current_user: User = Depends(get_current_user)):
    """Get user notification settings."""
    return current_user.notification_preferences

@router.put("/preferences", response_model=NotificationPreferences)
async def update_preferences(
    prefs: NotificationPreferences, 
    current_user: User = Depends(get_current_user)
):
    """Update notification settings."""
    current_user.notification_preferences = prefs
    await current_user.save()
    return current_user.notification_preferences

@router.get("", response_model=dict)
async def get_notification_history(
    skip: int = 0, 
    limit: int = 20, 
    current_user: User = Depends(get_current_user)
):
    """Get paginated notification history."""
    notifications = await Notification.find(
        Notification.user_id == str(current_user.id)
    ).sort("-created_at").skip(skip).limit(limit).to_list()
    
    total = await Notification.find(
        Notification.user_id == str(current_user.id)
    ).count()
    
    return {
        "items": notifications,
        "total": total,
        "skip": skip,
        "limit": limit
    }

@router.get("/unread-count", response_model=dict)
async def get_unread_count(current_user: User = Depends(get_current_user)):
    """Get unread notification count."""
    count = await Notification.find(
        Notification.user_id == str(current_user.id),
        Notification.is_read == False
    ).count()
    return {"unread_count": count}

@router.patch("/{notification_id}/read", status_code=200)
async def mark_as_read(
    notification_id: str,
    current_user: User = Depends(get_current_user)
):
    """Mark a single notification as read."""
    from beanie import PydanticObjectId

    try:
        obj_id = PydanticObjectId(notification_id)
    except (ValueError, TypeError) as exc:
        raise HTTPException(
            status_code=400, detail="Invalid notification ID"
        ) from exc

    notification = await Notification.get(obj_id)
    if not notification or notification.user_id != str(current_user.id):
        raise HTTPException(status_code=404, detail="Notification not found")

    notification.is_read = True
    await notification.save()
    return {"message": "Marked as read"}

@router.patch("/read-all", status_code=200)
async def mark_all_as_read(current_user: User = Depends(get_current_user)):
    """Mark all unread notifications as read."""
    await Notification.find(
        Notification.user_id == str(current_user.id),
        Notification.is_read == False
    ).update({"$set": {"is_read": True}})
    
    return {"message": "All marked as read"}

@router.delete("/{notification_id}", status_code=200)
async def delete_notification(
    notification_id: str,
    current_user: User = Depends(get_current_user)
):
    """Delete a single notification from history."""
    from beanie import PydanticObjectId

    try:
        obj_id = PydanticObjectId(notification_id)
    except (ValueError, TypeError) as exc:
        raise HTTPException(
            status_code=400, detail="Invalid notification ID"
        ) from exc

    notification = await Notification.get(obj_id)
    if not notification or notification.user_id != str(current_user.id):
        raise HTTPException(status_code=404, detail="Notification not found")

    await notification.delete()
    return {"message": "Deleted successfully"}
