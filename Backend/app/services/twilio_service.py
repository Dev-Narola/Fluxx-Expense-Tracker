"""
Twilio SMS service for borrow/lend messages.

Sends run on a worker thread so they can't block the event loop. Failures come
back as ``{"ok": False, ...}`` so callers can log them; nothing raises into the
request.

Configuration:
  * ``TWILIO_ACCOUNT_SID``   — your account SID (ACxxxx).
  * ``TWILIO_AUTH_TOKEN``    — auth token.
  * ``TWILIO_PHONE_NUMBER``  — sender E.164 number (e.g. +14155551234).
"""
from __future__ import annotations

import asyncio
import logging
import re
from typing import Any, Dict, Optional

logger = logging.getLogger(__name__)

_SIGNATURE = "— Sent via Flux"
_MAX_TEMPLATE_CHARS = 300
_PLACEHOLDER = re.compile(r"\{(\w+)\}")

# The PRD's wording. Users can replace any of them from Settings.
DEFAULT_SMS_TEMPLATES: Dict[str, str] = {
    "lent": f"Hi {{contact}}, {{user}} has recorded lending {{amount}} to you on {{date}}.{{reason}} {_SIGNATURE}",
    "borrowed": f"Hi {{contact}}, {{user}} has recorded borrowing {{amount}} from you on {{date}}.{{reason}} {_SIGNATURE}",
    "settlement": f"Hi {{contact}}, {{user}} has recorded a repayment of {{amount}}. Remaining: {{remaining}}. {_SIGNATURE}",
    "reminder_lent": f"Hi {{contact}}, a friendly reminder: you have {{remaining}} pending to repay {{user}}{{due}}. {_SIGNATURE}",
    "reminder_borrowed": f"Hi {{contact}}, a friendly reminder: {{user}} has {{remaining}} pending to repay you{{due}}. {_SIGNATURE}",
}
SMS_PLACEHOLDERS = ["contact", "user", "amount", "remaining", "date", "reason", "due"]


def validate_sms_template(text: str) -> Optional[str]:
    """Returns what's wrong with a user's template, or None if it's fine."""
    if len(text) > _MAX_TEMPLATE_CHARS:
        return f"Template must be {_MAX_TEMPLATE_CHARS} characters or fewer."
    unknown = set(_PLACEHOLDER.findall(text)) - set(SMS_PLACEHOLDERS)
    if unknown:
        return f"Unknown placeholder: {{{sorted(unknown)[0]}}}"
    return None


_OLD_CURRENCY = re.compile(r"(?:₹|Rs\.?|INR)\s?(?=\{(?:amount|remaining)\})", re.I)


def strip_old_currency(template: str) -> str:
    """{amount} now includes the currency sign, so a template saved as "₹{amount}"
    would show it twice."""
    return _OLD_CURRENCY.sub("", template)


def render_sms(template: str, **values: str) -> str:
    """Plain substitution. Never str.format: templates are user input, and format
    strings can reach into object attributes."""
    return _PLACEHOLDER.sub(lambda m: values.get(m.group(1), m.group(0)), template)


STATUS_CALLBACK_PATH = "/v1/webhooks/twilio/sms-status"


def status_callback_url() -> str:
    from app.core.config import settings

    return settings.APP_URL.rstrip("/") + STATUS_CALLBACK_PATH


def server_can_text(phone: str) -> bool:
    """Is Twilio set up, and allowed to text this number's country?"""
    from app.core.config import settings

    if not (settings.TWILIO_ACCOUNT_SID and settings.TWILIO_AUTH_TOKEN):
        return False
    if not (settings.TWILIO_PHONE_NUMBER or settings.TWILIO_MESSAGING_SERVICE_SID):
        return False
    codes = settings.sms_country_codes
    return not codes or any(phone.startswith(f"+{code}") for code in codes)


class TwilioService:
    """Best-effort wrapper around the Twilio Messaging API."""

    _configured = False
    _client = None  # Twilio Client instance, lazily initialised.

    # ── Lifecycle ─────────────────────────────────────────────────

    @classmethod
    def _ensure_configured(cls) -> bool:
        """
        Lazy-init the Twilio client. Returns True if configured, False
        if credentials are missing (in which case sends are no-ops).
        """
        if cls._configured:
            return cls._client is not None

        from app.core.config import settings

        sid = getattr(settings, "TWILIO_ACCOUNT_SID", "") or ""
        token = getattr(settings, "TWILIO_AUTH_TOKEN", "") or ""
        if not (sid and token):
            cls._configured = True
            cls._client = None
            return False

        try:
            from twilio.rest import Client  # type: ignore

            cls._client = Client(sid, token)
            cls._configured = True
            logger.info("Twilio client initialised.")
            return True
        except Exception as exc:
            logger.exception("Twilio client init failed: %s", exc)
            cls._configured = True
            cls._client = None
            return False

    # ── Send helpers ──────────────────────────────────────────────

    @classmethod
    async def send_sms(
        cls,
        to_phone: str,
        body: str,
    ) -> Dict[str, Any]:
        """
        Send an SMS to ``to_phone`` (E.164). Returns a dict::

            {
              "ok": bool,
              "sid": str | None,
              "status": str | None,   # Twilio status, e.g. "queued"
              "error": str | None,
            }
        """
        # Read settings once. Cheaper than reimporting inside ``_ensure_configured``.
        from app.core.config import settings

        from_number = getattr(settings, "TWILIO_PHONE_NUMBER", "") or ""
        service_sid = getattr(settings, "TWILIO_MESSAGING_SERVICE_SID", "") or ""
        sid = getattr(settings, "TWILIO_ACCOUNT_SID", "") or ""
        token = getattr(settings, "TWILIO_AUTH_TOKEN", "") or ""

        if not (from_number or service_sid):
            # Cheaper short-circuit: don't even bother initialising the SDK.
            return {
                "ok": False,
                "sid": None,
                "status": None,
                "error": "TWILIO_PHONE_NUMBER not set",
            }

        if not (sid and token):
            logger.warning(
                "Twilio not configured — SMS to %s dropped (body=%r).",
                to_phone,
                body[:60],
            )
            return {"ok": False, "sid": None, "status": None, "error": "not configured"}

        if not cls._ensure_configured():
            logger.warning(
                "Twilio client unavailable — SMS to %s dropped (body=%r).",
                to_phone,
                body[:60],
            )
            return {"ok": False, "sid": None, "status": None, "error": "client unavailable"}

        try:
            result = await asyncio.to_thread(
                cls._send_blocking, from_number, to_phone, body
            )
        except Exception as exc:
            logger.exception("Twilio send raised: %s", exc)
            return {"ok": False, "sid": None, "status": None, "error": str(exc)}
        return result

    @classmethod
    def _send_blocking(
        cls, from_phone: str, to_phone: str, body: str
    ) -> Dict[str, Any]:
        from app.core.config import settings

        extra = {}
        if settings.TWILIO_MESSAGING_SERVICE_SID:
            extra["messaging_service_sid"] = settings.TWILIO_MESSAGING_SERVICE_SID
        else:
            extra["from_"] = from_phone
        if settings.APP_URL:
            # Twilio reports the carrier's verdict here, so a blocked SMS doesn't look sent.
            extra["status_callback"] = status_callback_url()
        message = cls._client.messages.create(  # type: ignore[union-attr]
            body=body, to=to_phone, **extra
        )
        return {
            "ok": True,
            "sid": message.sid,
            "status": message.status,
            "error": None,
        }
