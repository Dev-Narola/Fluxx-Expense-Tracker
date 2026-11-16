"""
Notification service: quiet hours, history records and FCM delivery.

Every push carries ``type`` plus the ids from ``payload`` in its data, so the app
can open the right screen when it is tapped.
"""
from __future__ import annotations

import logging
import re
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, Optional

import pytz

from app.models.device_token import DeviceToken
from app.models.notification import Notification, NotificationDeliveryStatus
from app.models.user import NotificationPreferences, User
from app.services.fcm_service import FCMService

logger = logging.getLogger(__name__)

_TIME_RE = re.compile(r"^([01]\d|2[0-3]):([0-5]\d)$")


def _parse_hhmm(raw: str) -> Optional[tuple[int, int]]:
    """Return (hour, minute) or None for malformed input."""
    if not isinstance(raw, str):
        return None
    m = _TIME_RE.match(raw.strip())
    return (int(m.group(1)), int(m.group(2))) if m else None


class NotificationService:
    # ── Quiet hours ──────────────────────────────────────────────────

    @staticmethod
    def _user_now(prefs: NotificationPreferences) -> datetime:
        """The user's current local time, timezone-aware."""
        try:
            tz = pytz.timezone(prefs.timezone or "UTC")
        except pytz.UnknownTimeZoneError:
            logger.warning("Unknown user timezone %r, falling back to UTC", prefs.timezone)
            tz = pytz.UTC
        return datetime.now(tz)

    @classmethod
    def _is_quiet_hours(cls, prefs: NotificationPreferences) -> bool:
        """True inside the user's quiet window, including overnight ones (22:00 → 08:00).

        Malformed preferences count as "not quiet", so nothing gets lost to a typo.
        """
        if not prefs.quiet_hours_enabled:
            return False

        start = _parse_hhmm(prefs.quiet_hours_start)
        end = _parse_hhmm(prefs.quiet_hours_end)
        if start is None or end is None:
            logger.warning(
                "Malformed quiet hours %s/%s, ignoring.",
                prefs.quiet_hours_start,
                prefs.quiet_hours_end,
            )
            return False

        now = cls._user_now(prefs)
        start_dt = now.replace(hour=start[0], minute=start[1], second=0, microsecond=0)
        end_dt = now.replace(hour=end[0], minute=end[1], second=0, microsecond=0)

        if start_dt == end_dt:
            # 00:00–00:00 means quiet all day; any other equal pair means no window.
            return prefs.quiet_hours_start == prefs.quiet_hours_end == "00:00"
        if start_dt < end_dt:
            return start_dt <= now <= end_dt
        return now >= start_dt or now <= end_dt

    @classmethod
    def _get_next_delivery_time(cls, prefs: NotificationPreferences) -> datetime:
        """The first moment after the current quiet window ends, in UTC."""
        end = _parse_hhmm(prefs.quiet_hours_end) or (8, 0)
        now = cls._user_now(prefs)
        delivery = now.replace(hour=end[0], minute=end[1], second=0, microsecond=0)
        if delivery <= now:
            delivery += timedelta(days=1)
        return delivery.astimezone(timezone.utc)

    # ── Dispatch ─────────────────────────────────────────────────────

    @classmethod
    async def dispatch(
        cls,
        user: User,
        type: str,
        title: str,
        body: str,
        payload: Optional[Dict[str, Any]] = None,
        is_critical: bool = False,
        dedupe_key: Optional[str] = None,
    ) -> Notification:
        """Record a notification, then push it now or hold it until quiet hours end.

        A ``dedupe_key`` makes this a no-op if that key was already used, so a job
        retry or a repeat threshold crossing doesn't notify twice.
        """
        if dedupe_key:
            existing = await Notification.find_one(
                Notification.user_id == str(user.id), Notification.dedupe_key == dedupe_key
            )
            if existing:
                return existing

        notification = Notification(
            user_id=str(user.id), type=type, title=title, body=body,
            payload=payload or {}, dedupe_key=dedupe_key,
        )
        if cls._is_quiet_hours(user.notification_preferences) and not is_critical:
            notification.delivery_status = NotificationDeliveryStatus.PENDING
            notification.scheduled_for = cls._get_next_delivery_time(user.notification_preferences)
            await notification.insert()
            return notification

        await notification.insert()
        await cls._deliver(notification)
        return notification

    @staticmethod
    async def _deliver(notification: Notification) -> None:
        """Push one stored notification and record the outcome."""
        tokens = await DeviceToken.find(
            DeviceToken.user_id == notification.user_id,
            DeviceToken.is_active == True,  # noqa: E712
        ).to_list()

        status = NotificationDeliveryStatus.SENT
        error = None
        if not tokens:
            status = NotificationDeliveryStatus.FAILED
            error = "No active device tokens"
        else:
            result = await FCMService.send_notification(
                [t.fcm_token for t in tokens],
                notification.title,
                notification.body,
                {"type": notification.type, **notification.payload},
            )
            stale = set(result.get("stale_tokens") or [])
            for token in tokens:
                if token.fcm_token in stale:
                    token.is_active = False
                    await token.save()
            if result.get("success", 0) == 0:
                status = NotificationDeliveryStatus.FAILED
                error = result.get("error", "All tokens failed")

        notification.delivery_status = status
        notification.error_message = error
        notification.sent_at = (
            datetime.now(timezone.utc) if status == NotificationDeliveryStatus.SENT else None
        )
        await notification.save()

    @classmethod
    async def process_pending_notifications(cls) -> int:
        """Send notifications held back by quiet hours once their time has come."""
        due = await Notification.find(
            Notification.delivery_status == NotificationDeliveryStatus.PENDING,
            {"scheduled_for": {"$lte": datetime.now(timezone.utc)}},
        ).to_list()
        for notification in due:
            try:
                await cls._deliver(notification)
            except Exception:
                logger.exception("Deferred notification %s failed", notification.id)
        return len(due)
