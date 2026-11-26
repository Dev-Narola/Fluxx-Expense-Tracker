"""Two Flux users share one borrow/lend ledger; SMS delivery reports; policy pages; UTC times."""
from __future__ import annotations

from datetime import datetime, timezone

import httpx
import pytest

from app.core.config import settings
from app.models import Contact, LedgerEntry, Notification, User, Wallet
from app.services.twilio_service import TwilioService, status_callback_url
from app.utils.phone import normalize_indian_phone

NOW = datetime.now(timezone.utc).isoformat()


def _client(user):
    from app.main import create_app
    from app.utils.dependencies import get_current_user

    app = create_app()
    app.dependency_overrides[get_current_user] = lambda: user
    return httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app), base_url="http://test",
        headers={"True-Client-IP": "203.0.113.8", "User-Agent": "flux-test"},
    )


@pytest.fixture
def sms(monkeypatch):
    sent = []

    async def fake_send(cls, to_phone, body):
        sent.append((to_phone, body))
        return {"ok": True, "sid": f"SM{len(sent)}", "status": "queued", "error": None}

    monkeypatch.setattr(TwilioService, "send_sms", classmethod(fake_send))
    return sent


@pytest.fixture
async def bala(account):
    user = User(email="bala@example.com", name="Bala", phone="+919822222222", is_email_verified=True)
    user.notification_preferences.quiet_hours_enabled = False
    await user.insert()
    await Wallet(user_id=user.id, name="Main", is_default=True, initial_balance=1000.0).insert()
    asha, _ = account
    asha.phone = "+919811111111"
    await asha.save()
    return user


async def _balance(client):
    return (await client.get("/v1/wallet")).json()[0]["balance"]


async def _types(user):
    return [n.type for n in await Notification.find({"user_id": str(user.id)}).to_list()]


def test_phone_numbers_are_matched_in_one_form():
    assert normalize_indian_phone("+91 98222-22222") == "+919822222222"
    assert normalize_indian_phone("919822222222") == "+919822222222"
    assert normalize_indian_phone("12345") is None


async def test_linked_friends_see_and_change_the_same_entries(api, account, bala, sms, pushes):
    asha, _ = account
    friend = _client(bala)

    r = await api.post("/v1/contacts", data={"name": "Bala", "phone": "98222 22222"})
    assert r.status_code == 200, r.text
    contact = r.json()
    assert contact["flux_match"] == {"name": "Bala", "email": "ba***@example.com"}

    # Recorded before linking: SMS goes out, and the entry is shared once they link.
    first = (await api.post("/v1/ledger", json={
        "contact_id": contact["_id"], "direction": "lent", "amount": 300, "date": NOW,
    })).json()
    assert len(sms) == 1 and await _balance(api) == 9700

    r = await api.post(f"/v1/contacts/{contact['_id']}/link")
    assert r.status_code == 200, r.text
    assert r.json()["linked_user"]["name"] == "Bala"
    assert "ledger_linked" in await _types(bala)

    [theirs] = (await friend.get("/v1/contacts")).json()
    assert theirs["name"] == "Asha" and theirs["net_balance"] == -300
    assert theirs["linked_user"]["name"] == "Asha"

    # After linking: a push to the friend instead of an SMS.
    second = (await api.post("/v1/ledger", json={
        "contact_id": contact["_id"], "direction": "lent", "amount": 200, "date": NOW,
    })).json()
    assert len(sms) == 1
    assert "ledger_shared" in await _types(bala)
    copies = (await friend.get("/v1/ledger")).json()
    assert sorted((c["direction"], c["amount"]) for c in copies) == [("borrowed", 200), ("borrowed", 300)]

    # The friend repays 100: Asha's entry and wallet follow; Bala's wallet never moved for it.
    their_first = next(c for c in copies if c["amount"] == 300)
    r = await friend.post(f"/v1/ledger/{their_first['_id']}/settle", json={"amount": 100, "date": NOW})
    assert r.status_code == 200, r.text
    assert (await LedgerEntry.get(first["_id"])).remaining_amount == 200
    assert await _balance(api) == 9600 and await _balance(friend) == 1000

    # Asha edits; the friend's copy changes too.
    r = await api.put(f"/v1/ledger/{second['_id']}", json={"amount": 250})
    assert r.status_code == 200, r.text
    their_second = next(c for c in (await friend.get("/v1/ledger")).json() if c["amount"] == 250)
    assert await _balance(api) == 9550

    # The friend deletes it: gone for both, and Asha's wallet gets the 250 back.
    assert (await friend.delete(f"/v1/ledger/{their_second['_id']}")).status_code == 200
    assert await LedgerEntry.get(second["_id"]) is None
    assert await _balance(api) == 9800
    assert (await Contact.get(contact["_id"])).net_balance == 200

    # Unlinking keeps everyone's entries.
    assert (await api.delete(f"/v1/contacts/{contact['_id']}/link")).status_code == 200
    assert len((await friend.get("/v1/ledger")).json()) == 1
    assert (await LedgerEntry.get(first["_id"])).link_id is None


async def test_owner_hears_when_a_saved_contact_joins_flux(account, pushes):
    from app.routers.auth import _clean_phone, _offer_shared_ledgers

    asha, _ = account
    await Contact(user_id=asha.id, name="Chitra", phone="+919833333333").insert()
    chitra = User(email="chitra@example.com", name="Chitra", phone=_clean_phone("98333 33333"))
    await chitra.insert()
    assert chitra.phone == "+919833333333"
    await _offer_shared_ledgers(chitra)
    assert "ledger_match" in await _types(asha)


async def test_twilio_delivery_report_marks_failed_sms_and_tells_the_user(api, account, sms, monkeypatch):
    from twilio.request_validator import RequestValidator

    asha, _ = account
    monkeypatch.setattr(settings, "TWILIO_AUTH_TOKEN", "test-token")
    monkeypatch.setattr(settings, "APP_URL", "https://flux.example")
    contact = Contact(user_id=asha.id, name="Rohan", phone="+919876543210")
    await contact.insert()
    entry = (await api.post("/v1/ledger", json={
        "contact_id": str(contact.id), "direction": "lent", "amount": 50, "date": NOW,
    })).json()
    sid = (await LedgerEntry.get(entry["_id"])).sms_log[0].twilio_sid

    form = {"MessageSid": sid, "MessageStatus": "undelivered", "ErrorCode": "30007"}
    signature = RequestValidator("test-token").compute_signature(status_callback_url(), form)
    assert (await api.post("/v1/webhooks/twilio/sms-status", data=form,
                           headers={"X-Twilio-Signature": "bad"})).status_code == 403
    for _ in range(2):  # Twilio may repeat itself; the user hears once
        r = await api.post("/v1/webhooks/twilio/sms-status", data=form,
                           headers={"X-Twilio-Signature": signature})
        assert r.status_code == 200, r.text
    assert (await LedgerEntry.get(entry["_id"])).sms_log[0].status == "failed"
    assert (await _types(asha)).count("sms_failed") == 1

    text = (await api.get(f"/v1/ledger/{entry['_id']}/sms-text")).json()
    assert text["phone"] == "+919876543210" and "Asha" in text["body"]


async def test_policy_pages_are_public(api):
    privacy = await api.get("/privacy")
    assert privacy.status_code == 200 and "Delete account" in privacy.text
    assert (await api.get("/terms")).status_code == 200


async def test_times_leave_the_api_marked_as_utc(api, account, pushes):
    asha, _ = account
    await Notification(user_id=str(asha.id), type="test", title="t", body="b").insert()
    created = (await api.get("/v1/notifications")).json()["items"][0]["created_at"]
    assert created.endswith("Z") or created.endswith("+00:00"), created
