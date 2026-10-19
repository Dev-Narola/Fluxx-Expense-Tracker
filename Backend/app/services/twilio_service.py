"""
Twilio SMS service.

Sends SMS reminders for borrow/lend ledger entries. The previous codebase
referenced ``app.services.twilio_service`` in compiled ``__pycache__`` files
but the source module was never written — every reminder code-path was a
dead end.

Production:
  * Twilio Programmable Messaging API via the official ``twilio`` SDK.
  * All sends run on a worker thread to avoid blocking the FastAPI loop.
  * Failures return ``False`` so callers can log + update DB status; we
    never raise into the request lifecycle.

Configuration:
  * ``TWILIO_ACCOUNT_SID``   — your account SID (ACxxxx).
  * ``TWILIO_AUTH_TOKEN``    — auth token.
  * ``TWILIO_PHONE_NUMBER``  — sender E.164 number (e.g. +14155551234).
"""
from __future__ import annotations

import asyncio
import logging
from typing import Any, Dict, Optional

logger = logging.getLogger(__name__)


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
        sid = getattr(settings, "TWILIO_ACCOUNT_SID", "") or ""
        token = getattr(settings, "TWILIO_AUTH_TOKEN", "") or ""

        if not from_number:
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
        message = cls._client.messages.create(  # type: ignore[union-attr]
            body=body, from_=from_phone, to=to_phone
        )
        return {
            "ok": True,
            "sid": message.sid,
            "status": message.status,
            "error": None,
        }

    # ── High-level reminders ──────────────────────────────────────

    @staticmethod
    def _compose_loan_reminder(
        contact_name: str,
        amount: float,
        due_date_iso: Optional[str] = None,
        direction: str = "lent",
        user_name: str = "your contact",
    ) -> str:
        """Build a reminder SMS body. Pure function — easy to test."""
        due = f" (due {due_date_iso})" if due_date_iso else ""
        if direction == "lent":
            what = f"you have ₹{amount:,.2f} pending to repay {user_name}{due}"
        else:
            what = f"{user_name} has ₹{amount:,.2f} pending to repay you{due}"
        return f"Hi {contact_name}, a friendly reminder: {what}. — Sent via Flux"

    @staticmethod
    def _compose_settlement_thanks(contact_name: str, amount: float) -> str:
        """Build a settlement-thanks SMS body. Pure function — easy to test."""
        return (
            f"Hi {contact_name}, thanks for the ₹{amount:,.2f} payment! "
            f"Logged via Flux."
        )

    @classmethod
    async def send_loan_reminder(
        cls,
        to_phone: str,
        contact_name: str,
        amount: float,
        due_date_iso: Optional[str] = None,
        direction: str = "lent",
        user_name: str = "your contact",
    ) -> Dict[str, Any]:
        """Compose a friendly reminder and send it."""
        body = cls._compose_loan_reminder(
            contact_name=contact_name,
            amount=amount,
            due_date_iso=due_date_iso,
            direction=direction,
            user_name=user_name,
        )
        return await cls.send_sms(to_phone=to_phone, body=body)

    @classmethod
    async def send_settlement_thanks(
        cls,
        to_phone: str,
        contact_name: str,
        amount: float,
    ) -> Dict[str, Any]:
        body = cls._compose_settlement_thanks(
            contact_name=contact_name,
            amount=amount,
        )
        return await cls.send_sms(to_phone=to_phone, body=body)