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


def test_custom_template_is_filled_in_and_cant_reach_into_objects():
    from app.services.twilio_service import render_sms, validate_sms_template

    assert render_sms("Hi {contact}, ₹{amount}", contact="Alex", amount="1,234.50") == "Hi Alex, ₹1,234.50"
    assert validate_sms_template("Hi {contact}") is None
    assert "Unknown placeholder" in validate_sms_template("Hi {password}")
    assert "300" in validate_sms_template("x" * 301)
    # Attribute access stays as plain text rather than being evaluated.
    assert render_sms("{contact.__class__}", contact="Alex") == "{contact.__class__}"
