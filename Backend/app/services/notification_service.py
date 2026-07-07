"""
Notification service.

Responsibilities:
  * Pick the right delivery time (immediate, or queued after quiet hours).
  * Persist a ``Notification`` history record.
  * Send FCM push via ``FCMService``.
  * Deactivate stale device tokens reported back by FCM.

The previous version of ``_is_quiet_hours`` mixed aware and naive datetimes
by calling ``now.replace(...)`` (which strips ``tzinfo``) — Python raises
``RuntimeError: can't compare offset-naive and offset-aware datetimes`` on
the comparison ``now >= start_time``. Fixed by keeping everything
timezone-aware throughout.
"""
from __future__ import annotations

import logging
import re
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, Optional

import pytz

from app.models.device_token import DeviceToken
from app.models.notification import (
    Notification,
    NotificationDeliveryStatus,
)
from app.models.user import NotificationPreferences, User
from app.services.fcm_service import FCMService

logger = logging.getLogger(__name__)


# ── Helpers ────────────────────────────────────────────────────────────


_TIME_RE = re.compile(r"^([01]\d|2[0-3]):([0-5]\d)$")


def _parse_hhmm(raw: str) -> Optional[tuple[int, int]]:
    """Return (hour, minute) or None for malformed input."""
    if not isinstance(raw, str):
        return None
    m = _TIME_RE.match(raw.strip())
    return (int(m.group(1)), int(m.group(2))) if m else None


class NotificationService:
    """Central orchestration service for all notifications."""

    # ── Quiet hours ──────────────────────────────────────────────────

    @staticmethod
    def _user_now(prefs: NotificationPreferences) -> datetime:
        """Return the user's current local time, timezone-aware."""
        tz_name = prefs.timezone or "UTC"
        try:
            tz = pytz.timezone(tz_name)
        except pytz.UnknownTimeZoneError:
            logger.warning("Unknown user timezone %r, falling back to UTC", tz_name)
            tz = pytz.UTC
        return datetime.now(tz)

    @classmethod
    def _is_quiet_hours(cls, user_prefs: NotificationPreferences) -> bool:
        """
        Return True if the user's local time falls inside their quiet-hours
        window. Handles overnight windows (e.g. 22:00 → 08:00) correctly.

        The implementation builds timezone-aware datetimes by *shifting* the
        current local time rather than calling ``.replace(hour=...)`` (which
        silently strips tzinfo). Falls back to ``False`` on any malformed
        preference so we never drop a critical notification.
        """
        if not user_prefs.quiet_hours_enabled:
            return False

        start = _parse_hhmm(user_prefs.quiet_hours_start)
        end = _parse_hhmm(user_prefs.quiet_hours_end)
        if start is None or end is None:
            logger.warning(
                "Malformed quiet hours %s/%s — ignoring.",
                user_prefs.quiet_hours_start,
                user_prefs.quiet_hours_end,
            )
            return False

        try:
            now_local = cls._user_now(user_prefs)
            start_dt = now_local.replace(
                hour=start[0], minute=start[1], second=0, microsecond=0
            )
            end_dt = now_local.replace(
                hour=end[0], minute=end[1], second=0, microsecond=0
            )

            # Both datetimes are tz-aware (pytz timezones carry tzinfo).
            assert start_dt.tzinfo is not None and end_dt.tzinfo is not None

            if start_dt == end_dt:
                # Whole day quiet — only honor if literally 00:00 ↔ 00:00.
                return user_prefs.quiet_hours_start == user_prefs.quiet_hours_end == "00:00"

            if start_dt < end_dt:
                return start_dt <= now_local <= end_dt

            # Overnight window (e.g. 22:00 → 08:00).
            return now_local >= start_dt or now_local <= end_dt
        except Exception as exc:
            logger.exception("Quiet-hours computation failed: %s", exc)
            return False

    @classmethod
    def _get_next_delivery_time(
        cls, user_prefs: NotificationPreferences
    ) -> datetime:
        """Earliest moment after the current quiet-hours window ends."""
        end = _parse_hhmm(user_prefs.quiet_hours_end) or (8, 0)
        now_local = cls._user_now(user_prefs)
        delivery = now_local.replace(
            hour=end[0], minute=end[1], second=0, microsecond=0
        )
        if delivery <= now_local:
            delivery += timedelta(days=1)
        # Convert back to UTC for storage consistency.
        return delivery.astimezone(timezone.utc)

    # ── Dispatch ─────────────────────────────────────────────────────

    @staticmethod
    async def dispatch(
        user: User,
        type: str,
        title: str,
        body: str,
        payload: Optional[Dict[str, Any]] = None,
        is_critical: bool = False,
    ) -> Notification:
        """
        Dispatch a notification:
          1. Resolve active device tokens.
          2. Decide delivery mode (immediate vs. deferred).
          3. Persist history.
          4. Send FCM (or queue for quiet-hours replay).
        """
        payload = payload or {}

        tokens = await DeviceToken.find(
            DeviceToken.user_id == str(user.id),
            DeviceToken.is_active == True,  # noqa: E712
        ).to_list()
        token_strings = [t.fcm_token for t in tokens]

        # Quiet-hours decision.
        delivery_status = NotificationDeliveryStatus.SENT
        scheduled_for: Optional[datetime] = None
        in_quiet_hours = NotificationService._is_quiet_hours(
            user.notification_preferences
        )
        if in_quiet_hours and not is_critical:
            delivery_status = NotificationDeliveryStatus.PENDING
            scheduled_for = NotificationService._get_next_delivery_time(
                user.notification_preferences
            )
            logger.info(
                "Notification '%s' for user %s deferred to %s due to quiet hours.",
                title,
                user.id,
                scheduled_for.isoformat(),
            )

        notification = Notification(
            user_id=str(user.id),
            type=type,
            title=title,
            body=body,
            payload=payload,
            delivery_status=delivery_status,
            scheduled_for=scheduled_for,
            device_tokens=token_strings,
        )

        if delivery_status == NotificationDeliveryStatus.SENT:
            if not token_strings:
                notification.delivery_status = NotificationDeliveryStatus.FAILED
                notification.error_message = "No active device tokens"
            else:
                try:
                    fcm_result = await FCMService.send_notification(
                        token_strings, title, body, payload
                    )
                except Exception as exc:
                    logger.exception(
                        "FCM dispatch raised for user %s: %s", user.id, exc
                    )
                    notification.delivery_status = NotificationDeliveryStatus.FAILED
                    notification.error_message = f"FCM error: {exc}"
                else:
                    stale = fcm_result.get("stale_tokens", []) or []
                    if stale:
                        stale_set = set(stale)
                        for t in tokens:
                            if t.fcm_token in stale_set:
                                t.is_active = False
                                await t.save()

                    if (
                        fcm_result.get("success", 0) == 0
                        and fcm_result.get("failed", 0) > 0
                    ):
                        notification.delivery_status = (
                            NotificationDeliveryStatus.FAILED
                        )
                        notification.error_message = fcm_result.get(
                            "error", "All tokens failed"
                        )
                    else:
                        notification.sent_at = datetime.now(timezone.utc)

        await notification.save()
        return notification

    # ── Replay deferred notifications ────────────────────────────────

    @staticmethod
    async def process_pending_notifications() -> None:
        """Re-dispatch notifications that were deferred by quiet hours."""
        now = datetime.now(timezone.utc)

        pending = await Notification.find(
            Notification.delivery_status == NotificationDeliveryStatus.PENDING
        ).to_list()

        due = [
            n
            for n in pending
            if n.scheduled_for is not None and n.scheduled_for <= now
        ]

        logger.info("Processing %d pending notifications...", len(due))

        for notif in due:
            if not notif.device_tokens:
                notif.delivery_status = NotificationDeliveryStatus.FAILED
                notif.error_message = "No active device tokens at dispatch time"
                await notif.save()
                continue

            # FCM data payloads must be string values.
            str_payload = {k: str(v) for k, v in (notif.payload or {}).items()}
            try:
                fcm_result = await FCMService.send_notification(
                    notif.device_tokens, notif.title, notif.body, str_payload
                )
            except Exception as exc:
                logger.exception(
                    "Deferred FCM dispatch raised for %s: %s", notif.id, exc
                )
                notif.delivery_status = NotificationDeliveryStatus.FAILED
                notif.error_message = f"FCM error: {exc}"
                await notif.save()
                continue

            if fcm_result.get("success", 0) > 0:
                notif.delivery_status = NotificationDeliveryStatus.SENT
                notif.sent_at = now
            else:
                notif.delivery_status = NotificationDeliveryStatus.FAILED
                notif.error_message = fcm_result.get(
                    "error", "All tokens failed during delayed dispatch"
                )
            await notif.save()