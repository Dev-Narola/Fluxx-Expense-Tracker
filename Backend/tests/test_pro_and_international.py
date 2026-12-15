"""Flux Pro allowances, Google Play checks, the send-from-your-phone fallback, and users
outside India (their numbers, currency and dates)."""
import logging
from datetime import datetime, timedelta, timezone

import pytest

import app.routers.billing as billing
import app.routers.ledger as ledger
from app.core.config import settings
from app.models.user import User
from app.routers.auth import _apply_locale, _record_consent
from app.services import plan_service
from app.services.play_billing_service import PlayBillingError, entitlement
from app.services.twilio_service import TwilioService, strip_old_currency
from app.utils.money import money
from app.utils.phone import normalize_phone

NOW = datetime.now(timezone.utc)


@pytest.fixture
def texts(monkeypatch):
    sent = []

    async def fake_send(cls, to_phone, body):
        sent.append((to_phone, body))
        return {"ok": True, "sid": f"SM{len(sent)}", "status": "queued", "error": None}

    monkeypatch.setattr(TwilioService, "send_sms", classmethod(fake_send))
    return sent


async def _contact(api, phone="9876543210", name="Rohan"):
    r = await api.post("/v1/contacts", data={"name": name, "phone": phone})
    assert r.status_code in (200, 201), r.text
    return r.json()


async def _lend(api, contact_id, amount=500.0):
    r = await api.post("/v1/ledger", json={
        "contact_id": contact_id, "direction": "lent", "amount": amount, "date": NOW.isoformat(),
    })
    assert r.status_code == 201, r.text
    return r.json()


# ── Phone numbers and money for people outside India ───────────────────────


@pytest.mark.parametrize("raw, country, expected", [
    ("9876543210", "IN", "+919876543210"),
    ("+91 98765-43210", "US", "+919876543210"),
    ("(415) 555-0100", "US", "+14155550100"),
    ("1 415 555 0100", "US", "+14155550100"),
    ("07911 123456", "GB", "+447911123456"),
    ("0044 7911 123456", "IN", "+447911123456"),
    ("0412 345 678", "AU", "+61412345678"),
    ("022 1234", "IN", None),  # an Indian landline fragment
    ("12", "US", None),
    ("", "IN", None),
])
def test_numbers_become_international_using_the_users_country(raw, country, expected):
    assert normalize_phone(raw, country) == expected


@pytest.mark.parametrize("amount, currency, expected", [
    (150000, "INR", "₹1,50,000.00"),
    (1234567.5, "USD", "$1,234,567.50"),
    (-12.5, "EUR", "-€12.50"),
    (1234.4, "JPY", "¥1,234"),
    (10, "XYZ", "XYZ 10.00"),
])
def test_money_is_written_in_the_users_currency(amount, currency, expected):
    assert money(amount, currency) == expected


def test_old_templates_with_a_rupee_sign_dont_show_it_twice():
    assert strip_old_currency("Paid ₹{amount}, Rs. {remaining} left") == "Paid {amount}, {remaining} left"


async def test_sms_to_a_friend_abroad_uses_the_senders_currency(api, account, texts, pushes):
    user = account[0]
    user.country, user.currency = "US", "USD"
    await user.save()
    contact = await _contact(api, "(415) 555-0100")
    assert contact["phone"] == "+14155550100"
    await _lend(api, contact["_id"], 42.5)
    to, body = texts[0]
    assert to == "+14155550100" and "lending $42.50 to you" in body


def test_locale_and_consent_are_recorded_at_sign_up():
    user = User(email="a@b.co", name="A")
    _apply_locale(user, "GB", "GBP", "Europe/London")
    _record_consent(user, True)
    assert (user.country, user.currency, user.notification_preferences.timezone) == ("GB", "GBP", "Europe/London")
    assert user.terms_accepted_at is not None and user.terms_version
    _apply_locale(user, None, None, "Not/AZone")  # unknown zones are ignored
    assert user.notification_preferences.timezone == "Europe/London"


async def test_profile_update_sets_country_currency_and_time_zone(api, account):
    r = await api.put("/v1/auth/update-profile", json={"country": "DE", "currency": "EUR", "timezone": "Europe/Berlin"})
    assert r.status_code == 200, r.text
    assert (r.json()["country"], r.json()["currency"]) == ("DE", "EUR")
    assert (await api.put("/v1/auth/update-profile", json={"timezone": "Mars/Base"})).status_code == 422
    assert (await api.put("/v1/auth/update-profile", json={"currency": "euro"})).status_code == 422


# ── SMS: Flux's number when it can, the user's own phone when it can't ─────


async def test_sms_falls_back_to_the_users_phone_where_flux_cant_text(api, account, texts, monkeypatch):
    monkeypatch.setattr(ledger, "server_can_text", lambda phone: False)
    contact = await _contact(api)
    sms = (await _lend(api, contact["_id"]))["sms"]
    assert sms["status"] == "send_from_phone" and sms["reason"] == "unavailable"
    assert sms["phone"] == "+919876543210" and "lending ₹500.00" in sms["body"]
    assert texts == []


async def test_free_sms_allowance_then_the_users_phone(api, account, texts, pushes, monkeypatch):
    monkeypatch.setattr(settings, "FREE_SMS_PER_MONTH", 2)
    contact = await _contact(api)
    statuses = [(await _lend(api, contact["_id"]))["sms"]["status"] for _ in range(3)]
    assert statuses == ["queued", "queued", "send_from_phone"]
    assert len(texts) == 2

    entry = (await _lend(api, contact["_id"]))
    r = await api.post(f"/v1/ledger/{entry['_id']}/sms")
    assert r.status_code == 402
    assert r.json()["detail"]["code"] == "limit_reached" and r.json()["detail"]["body"]


async def test_failed_send_gives_the_allowance_back(api, account, pushes, monkeypatch):
    async def failing(cls, to_phone, body):
        return {"ok": False, "sid": None, "status": None, "error": "boom"}

    monkeypatch.setattr(TwilioService, "send_sms", classmethod(failing))
    contact = await _contact(api)
    await _lend(api, contact["_id"])
    user = await User.get(account[0].id)
    assert plan_service.used(user, "sms") == 0


async def test_pro_users_have_no_sms_limit(api, account, texts, pushes, monkeypatch):
    monkeypatch.setattr(settings, "FREE_SMS_PER_MONTH", 0)
    user = account[0]
    user.pro_until = NOW + timedelta(days=30)
    await user.save()
    contact = await _contact(api)
    assert (await _lend(api, contact["_id"]))["sms"]["status"] == "queued"


async def test_allowance_resets_in_a_new_month(account, monkeypatch):
    monkeypatch.setattr(settings, "FREE_SCANS_PER_MONTH", 1)
    user = account[0]
    assert await plan_service.use_allowance(user, "scan") is True
    assert await plan_service.use_allowance(user, "scan") is False
    user.usage_month = "2001-01"  # as if the count were from an old month
    await user.save()
    assert await plan_service.use_allowance(user, "scan") is True


# ── Google Play ────────────────────────────────────────────────────────────


def _play(state="SUBSCRIPTION_STATE_ACTIVE", days=30):
    expiry = (NOW + timedelta(days=days)).isoformat().replace("+00:00", "Z")
    return {"subscriptionState": state, "lineItems": [{"productId": "flux_pro", "expiryTime": expiry}]}


def test_only_paid_up_states_count_as_pro():
    assert entitlement(_play())[0] is not None
    assert entitlement(_play("SUBSCRIPTION_STATE_CANCELED"))[0] is not None  # paid until expiry
    assert entitlement(_play("SUBSCRIPTION_STATE_EXPIRED"))[0] is None
    assert entitlement(_play("SUBSCRIPTION_STATE_PENDING"))[0] is None


async def test_purchase_makes_the_account_pro_only_when_google_agrees(api, account, monkeypatch):
    answers = {"good-token-123": _play(), "expired-token": _play("SUBSCRIPTION_STATE_EXPIRED")}

    async def fake_fetch(token):
        if token not in answers:
            raise PlayBillingError("Google Play doesn't recognise this purchase.")
        return answers[token]

    monkeypatch.setattr(billing, "fetch_subscription", fake_fetch)
    status = (await api.get("/v1/billing/status")).json()
    assert status["is_pro"] is False and status["allowances"]["sms"]["limit"] == settings.FREE_SMS_PER_MONTH

    bad = await api.post("/v1/billing/google/verify", json={"product_id": "flux_pro", "purchase_token": "forged-token"})
    assert bad.status_code == 502
    expired = await api.post("/v1/billing/google/verify", json={"product_id": "flux_pro", "purchase_token": "expired-token"})
    assert expired.status_code == 402
    wrong = await api.post("/v1/billing/google/verify", json={"product_id": "something", "purchase_token": "good-token-123"})
    assert wrong.status_code == 422

    ok = await api.post("/v1/billing/google/verify", json={"product_id": "flux_pro", "purchase_token": "good-token-123"})
    assert ok.status_code == 200, ok.text
    assert ok.json()["is_pro"] is True and ok.json()["allowances"]["sms"]["limit"] is None


async def test_one_purchase_cant_make_two_accounts_pro(api, account, monkeypatch):
    async def fake_fetch(token):
        return _play()

    monkeypatch.setattr(billing, "fetch_subscription", fake_fetch)
    other = User(email="other@example.com", name="Other", pro_token_hash=billing.token_hash("shared-token-1"))
    await other.insert()
    r = await api.post("/v1/billing/google/verify", json={"product_id": "flux_pro", "purchase_token": "shared-token-1"})
    assert r.status_code == 409


async def test_status_rechecks_google_after_the_paid_period_ends(api, account, monkeypatch):
    user = account[0]
    user.pro_until = NOW - timedelta(minutes=5)
    user.pro_purchase_token = "renewing-token"
    await user.save()

    async def fake_fetch(token):
        return _play(days=30)  # Google renewed it

    monkeypatch.setattr(billing, "fetch_subscription", fake_fetch)
    assert (await api.get("/v1/billing/status")).json()["is_pro"] is True


# ── Small fixes ────────────────────────────────────────────────────────────


def test_http_client_logs_dont_print_urls_with_tokens():
    from app.core.logging_config import configure_logging

    configure_logging()
    assert logging.getLogger("httpx").getEffectiveLevel() >= logging.WARNING


@pytest.mark.parametrize("sender, body, amount", [
    ("72166", "Chase: You made a $42.50 transaction with AMAZON on Dec 14.", 42.5),
    ("BARCLY", "You spent £12.99 at TESCO with card ending 1234.", 12.99),
    ("ENBD", "AED 120.00 was debited from your account at CARREFOUR", 120.0),
    ("AD-HDFCBK", "Rs.500 debited from a/c XX1234 to VPA shop@okhdfc", 500.0),
])
def test_bank_sms_from_other_countries_is_read(sender, body, amount):
    from app.services.sms_parser import parse_sms

    parsed = parse_sms(sender, body, NOW)
    assert parsed.is_transaction and parsed.amount == amount


@pytest.mark.parametrize("sender, body", [
    ("9876543210", "Rs 500 debited"),  # a person's number, not a bank
    ("HDFCBK", "Your form 2 is ready"),  # "rm 2" is not ringgit
])
def test_messages_that_are_not_bank_payments_are_ignored(sender, body):
    from app.services.sms_parser import parse_sms

    assert not parse_sms(sender, body, NOW).is_transaction
