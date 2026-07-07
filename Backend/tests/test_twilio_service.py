"""
Tests for the Twilio SMS service (Batch 2D) and the unified notification
dispatcher (Batch 4B).
"""
from __future__ import annotations

from datetime import datetime, timezone
from unittest.mock import AsyncMock, MagicMock, patch

import pytest


# ── TwilioService ───────────────────────────────────────────────────────


def test_twilio_drops_when_not_configured(monkeypatch):
    """
    No ``TWILIO_ACCOUNT_SID`` / ``TWILIO_AUTH_TOKEN`` → send is a no-op
    that returns ``ok=False`` (logged so devs can see why an SMS didn't
    actually go out).
    """
    from app.services.twilio_service import TwilioService

    monkeypatch.setattr("app.core.config.settings", type("S", (), {
        "TWILIO_ACCOUNT_SID": "",
        "TWILIO_AUTH_TOKEN": "",
        "TWILIO_PHONE_NUMBER": "+15005550006",
    })())
    TwilioService._configured = False
    TwilioService._client = None

    import asyncio
    result = asyncio.run(TwilioService.send_sms(to_phone="+15005550006", body="hello"))
    assert result["ok"] is False
    assert result["sid"] is None
    assert "not configured" in (result["error"] or "")


def test_twilio_uses_sender_number(monkeypatch):
    """
    When credentials are present but ``TWILIO_PHONE_NUMBER`` is missing,
    we must refuse to send — otherwise the Twilio SDK raises deep inside
    with a confusing error.
    """
    from app.services.twilio_service import TwilioService

    settings = type("S", (), {
        "TWILIO_ACCOUNT_SID": "AC" + "x" * 32,
        "TWILIO_AUTH_TOKEN": "y" * 32,
        "TWILIO_PHONE_NUMBER": "",
    })()
    monkeypatch.setattr("app.core.config.settings", settings)

    # Reset the configured-cache so we re-read settings.
    TwilioService._configured = False
    TwilioService._client = None

    import asyncio
    result = asyncio.run(TwilioService.send_sms(to_phone="+15005550006", body="hi"))

    assert result["ok"] is False
    assert "TWILIO_PHONE_NUMBER" in (result["error"] or ""), result
    # We never instantiate a real Twilio Client because the credentials
    # path is short-circuited.
    assert TwilioService._client is None


def test_twilio_loan_reminder_includes_amount_and_due_date():
    """Loan reminder body must mention the contact and the amount."""
    from app.services.twilio_service import TwilioService

    body = TwilioService._compose_loan_reminder(  # type: ignore[attr-defined]
        contact_name="Alex",
        amount=1234.5,
        due_date_iso="2026-08-01",
        direction="lent",
    )
    assert "Alex" in body
    assert "1,234.50" in body
    assert "2026-08-01" in body


def test_twilio_settlement_thanks_mentions_amount():
    from app.services.twilio_service import TwilioService

    body = TwilioService._compose_settlement_thanks(  # type: ignore[attr-defined]
        contact_name="Bea",
        amount=789.0,
    )
    assert "Bea" in body
    assert "789.00" in body
