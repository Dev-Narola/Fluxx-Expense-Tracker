import logging
import pytz
from datetime import datetime, timezone, timedelta
from typing import Dict, Any, Optional

from app.models.user import User, NotificationPreferences
from app.models.device_token import DeviceToken
from app.models.notification import Notification, NotificationDeliveryStatus
from app.services.fcm_service import FCMService

logger = logging.getLogger(__name__)

class NotificationService:
    """
    Central orchestration service for all Notifications.
    """
    
    @staticmethod
    def _is_quiet_hours(user_prefs: NotificationPreferences) -> bool:
        if not user_prefs.quiet_hours_enabled:
            return False
            
        try:
            # Get user's current time in their timezone
            user_tz = pytz.timezone(user_prefs.timezone)
            now = datetime.now(user_tz)
            
            # Parse start/end times (format "HH:MM")
            start_hour, start_minute = map(int, user_prefs.quiet_hours_start.split(':'))
            end_hour, end_minute = map(int, user_prefs.quiet_hours_end.split(':'))
            
            start_time = now.replace(hour=start_hour, minute=start_minute, second=0, microsecond=0)
            end_time = now.replace(hour=end_hour, minute=end_minute, second=0, microsecond=0)
            
            # Case 1: Quiet hours span across midnight (e.g., 22:00 to 08:00)
            if start_time > end_time:
                return now >= start_time or now <= end_time
            # Case 2: Quiet hours within the same day (e.g., 14:00 to 16:00)
            else:
                return start_time <= now <= end_time
        except Exception as e:
            logger.error(f"Error calculating quiet hours: {e}")
            return False
            
    @staticmethod
    def _get_next_delivery_time(user_prefs: NotificationPreferences) -> datetime:
        """Returns the next available time after quiet hours."""
        user_tz = pytz.timezone(user_prefs.timezone)
        now = datetime.now(user_tz)
        
        end_hour, end_minute = map(int, user_prefs.quiet_hours_end.split(':'))
        delivery_time = now.replace(hour=end_hour, minute=end_minute, second=0, microsecond=0)
        
        if delivery_time <= now:
            # If end time has already passed today, delivery is tomorrow
            delivery_time += timedelta(days=1)
            
        return delivery_time.astimezone(timezone.utc)

    @staticmethod
    async def dispatch(
        user: User,
        type: str,
        title: str,
        body: str,
        payload: Optional[Dict[str, Any]] = None,
        is_critical: bool = False
    ) -> Notification:
        """
        Dispatches a notification to the user.
        Checks preferences, respects quiet hours (unless is_critical), 
        saves history, and sends FCM push.
        """
        payload = payload or {}
        
        # 1. Fetch user's active device tokens
        tokens = await DeviceToken.find(
            DeviceToken.user_id == str(user.id),
            DeviceToken.is_active == True
        ).to_list()
        
        token_strings = [t.fcm_token for t in tokens]
        
        # 2. Check Quiet Hours
        delivery_status = NotificationDeliveryStatus.SENT
        scheduled_for = None
        
        in_quiet_hours = NotificationService._is_quiet_hours(user.notification_preferences)
        if in_quiet_hours and not is_critical:
            delivery_status = NotificationDeliveryStatus.PENDING
            scheduled_for = NotificationService._get_next_delivery_time(user.notification_preferences)
            logger.info(f"Notification '{title}' for user {user.id} deferred to {scheduled_for} due to quiet hours.")
        
        # 3. Create Notification History Record
        notification = Notification(
            user_id=str(user.id),
            type=type,
            title=title,
            body=body,
            payload=payload,
            delivery_status=delivery_status,
            scheduled_for=scheduled_for,
            device_tokens=token_strings
        )
        
        # 4. Dispatch FCM if not pending
        if delivery_status == NotificationDeliveryStatus.SENT:
            if not token_strings:
                notification.delivery_status = NotificationDeliveryStatus.FAILED
                notification.error_message = "No active device tokens"
            else:
                fcm_result = await FCMService.send_notification(token_strings, title, body, payload)
                
                # Cleanup stale tokens
                stale_tokens = fcm_result.get("stale_tokens", [])
                if stale_tokens:
                    for t in tokens:
                        if t.fcm_token in stale_tokens:
                            t.is_active = False
                            await t.save()
                            
                # If all failed
                if fcm_result.get("success", 0) == 0 and fcm_result.get("failed", 0) > 0:
                    notification.delivery_status = NotificationDeliveryStatus.FAILED
                    notification.error_message = fcm_result.get("error", "All tokens failed")
                else:
                    notification.sent_at = datetime.now(timezone.utc)
                    
        await notification.save()
        return notification
        
    @staticmethod
    async def process_pending_notifications():
        """
        To be called by a cron job (e.g., every 5-10 minutes or hourly) 
        to dispatch notifications that were held due to quiet hours.
        """
        now = datetime.now(timezone.utc)
        pending_notifications = await Notification.find(
            Notification.delivery_status == NotificationDeliveryStatus.PENDING,
            Notification.scheduled_for != None,  # noqa: E711 – Beanie requires != None, not `is not None`
        ).to_list()
        
        # Filter in Python to avoid the Optional[datetime] comparison issue at the query level
        pending_notifications = [
            n for n in pending_notifications
            if n.scheduled_for is not None and n.scheduled_for <= now
        ]
        
        logger.info(f"Processing {len(pending_notifications)} pending notifications...")
        
        for notif in pending_notifications:
            if not notif.device_tokens:
                notif.delivery_status = NotificationDeliveryStatus.FAILED
                notif.error_message = "No active device tokens at time of dispatch"
                await notif.save()
                continue
                
            # Coerce payload values to strings as FCM only supports string data payloads
            str_payload = {k: str(v) for k, v in notif.payload.items()}
            fcm_result = await FCMService.send_notification(notif.device_tokens, notif.title, notif.body, str_payload)
            
            if fcm_result.get("success", 0) > 0:
                notif.delivery_status = NotificationDeliveryStatus.SENT
                notif.sent_at = now
            else:
                notif.delivery_status = NotificationDeliveryStatus.FAILED
                notif.error_message = fcm_result.get("error", "All tokens failed during delayed dispatch")
                
            await notif.save()
