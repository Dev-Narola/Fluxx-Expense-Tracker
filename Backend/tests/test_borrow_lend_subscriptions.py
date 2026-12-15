"""Borrow/lend with Twilio SMS, and subscription rules, through the real app."""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

import pytest

from app.models import Contact, LedgerEntry, Notification, Subscription, WalletTransaction
from app.models.subscription import SubscriptionStatus
from app.services.twilio_service import TwilioService

NOW = datetime.now(timezone.utc)


@pytest.fixture
def sms(monkeypatch):
    sent = []

    async def fake_send(cls, to_phone, body):
        sent.append((to_phone, body))
        return {"ok": True, "sid": "SM1", "status": "queued", "error": None}

    monkeypatch.setattr(TwilioService, "send_sms", classmethod(fake_send))
    return sent


@pytest.fixture
async def contact(account):
    user, _ = account
    contact = Contact(user_id=user.id, name="Rohan", phone="+919876543210")
    await contact.insert()
    return contact


async def _entry(api, contact, direction="lent", amount=1000.0, **extra):
    params = {"send_sms": extra.pop("send_sms", True)}
    r = await api.post("/v1/ledger", params=params, json={
        "contact_id": str(contact.id), "direction": direction, "amount": amount,
        "date": NOW.isoformat(), **extra,
    })
    assert r.status_code == 201, r.text
    return r.json()


async def _balance(api):
    return (await api.get("/v1/wallet")).json()[0]["balance"]


# ── Add to wallet ───────────────────────────────────────────────────────


async def test_borrowing_leaves_the_wallet_alone_by_default(api, contact, sms, pushes):
    await _entry(api, contact, "borrowed")
    assert await _balance(api) == 10000.0
    assert (await Contact.get(contact.id)).net_balance == -1000.0


async def test_borrow_with_add_to_wallet_credits_and_repaying_debits(api, contact, sms, pushes):
    entry = await _entry(api, contact, "borrowed", add_to_wallet=True)
    assert entry["added_to_wallet"] is True
    assert await _balance(api) == 11000.0

    r = await api.post(f"/v1/ledger/{entry['_id']}/settle", json={"amount": 400.0, "date": NOW.isoformat()})
    assert r.status_code == 200, r.text
    assert await _balance(api) == 10600.0
    assert (await Contact.get(contact.id)).net_balance == -600.0

    assert (await api.delete(f"/v1/ledger/{entry['_id']}")).status_code == 200
    assert await _balance(api) == 10000.0
    assert (await Contact.get(contact.id)).net_balance == 0.0


async def test_repaying_a_borrow_not_in_the_wallet_leaves_it_alone(api, contact, sms, pushes):
    entry = await _entry(api, contact, "borrowed")
    await api.post(f"/v1/ledger/{entry['_id']}/settle", json={"amount": 400.0, "date": NOW.isoformat()})
    assert await _balance(api) == 10000.0


async def test_add_to_wallet_is_ignored_when_lending(api, contact, sms, pushes):
    entry = await _entry(api, contact, "lent", add_to_wallet=True)
    assert entry["added_to_wallet"] is False
    assert await _balance(api) == 9000.0


# ── Editing entries ─────────────────────────────────────────────────────


async def test_editing_the_amount_corrects_balance_wallet_and_remaining(api, contact, sms, pushes):
    entry = await _entry(api, contact, "lent", 1000.0)
    await api.post(f"/v1/ledger/{entry['_id']}/settle", json={"amount": 300.0, "date": NOW.isoformat()})

    r = await api.put(f"/v1/ledger/{entry['_id']}", json={"amount": 1500.0, "reason": "Rent"})
    assert r.status_code == 200, r.text
    body = r.json()
    assert (body["amount"], body["remaining_amount"], body["reason"]) == (1500.0, 1200.0, "Rent")
    assert body["status"] == "partially_settled"
    assert (await Contact.get(contact.id)).net_balance == 1200.0
    assert await _balance(api) == 8800.0  # 10000 - 1500 + 300


async def test_amount_cant_go_below_what_is_already_settled(api, contact, sms, pushes):
    entry = await _entry(api, contact, "lent", 1000.0)
    await api.post(f"/v1/ledger/{entry['_id']}/settle", json={"amount": 600.0, "date": NOW.isoformat()})
    r = await api.put(f"/v1/ledger/{entry['_id']}", json={"amount": 500.0})
    assert r.status_code == 422 and "600.00" in r.text


async def test_lowering_the_amount_to_the_settled_part_settles_the_entry(api, contact, sms, pushes):
    entry = await _entry(api, contact, "lent", 1000.0)
    await api.post(f"/v1/ledger/{entry['_id']}/settle", json={"amount": 600.0, "date": NOW.isoformat()})
    r = await api.put(f"/v1/ledger/{entry['_id']}", json={"amount": 600.0})
    assert r.json()["status"] == "settled" and r.json()["remaining_amount"] == 0.0


async def test_settlement_validation(api, contact, sms, pushes):
    entry = await _entry(api, contact, "lent", 100.0)
    for amount in (-1, 0):
        r = await api.post(f"/v1/ledger/{entry['_id']}/settle", json={"amount": amount, "date": NOW.isoformat()})
        assert r.status_code == 422
    r = await api.post(f"/v1/ledger/{entry['_id']}/settle", json={"amount": 101, "date": NOW.isoformat()})
    assert r.status_code == 422


# ── SMS ─────────────────────────────────────────────────────────────────


async def test_sms_goes_out_by_default_and_the_user_is_told(api, contact, sms, pushes):
    await _entry(api, contact, "lent", 150000.0, reason="Car")
    to, body = sms[0]
    assert to == "+919876543210"
    assert "Asha has recorded lending ₹1,50,000.00 to you on" in body  # Indian grouping
    assert "Reason: Car." in body and "Sent via Flux" in body

    stored = await LedgerEntry.find_one({"contact_id": contact.id})
    assert [s.status for s in stored.sms_log] == ["sent"]
    assert await Notification.find_one({"type": "sms_sent"}) is not None


async def test_failed_sms_is_logged_and_reported_to_the_user(api, contact, pushes, monkeypatch):
    async def failing(cls, to_phone, body):
        return {"ok": False, "sid": None, "status": None, "error": "not configured"}

    monkeypatch.setattr(TwilioService, "send_sms", classmethod(failing))
    await _entry(api, contact)

    stored = await LedgerEntry.find_one({"contact_id": contact.id})
    assert stored.sms_log[-1].status == "failed"
    assert await Notification.find_one({"type": "sms_failed"}) is not None


async def test_turning_off_sms_confirmations_still_sends_the_sms(api, contact, sms, account, pushes):
    account[0].notification_preferences.sms_delivery = False
    await _entry(api, contact)
    assert len(sms) == 1
    assert await Notification.find_one({"type": "sms_sent"}) is None


async def test_contact_auto_sms_can_be_switched_off_over_the_api(api, contact, sms, pushes):
    r = await api.put(f"/v1/contacts/{contact.id}", data={"auto_sms": "false"})
    assert r.status_code == 200 and r.json()["auto_sms"] is False
    await _entry(api, contact)
    assert sms == []


async def test_custom_sms_template_is_used_and_can_be_reset(api, contact, sms, pushes):
    r = await api.put(
        "/v1/ledger/sms-templates",
        json={"templates": {"lent": "{contact}, I lent you ₹{amount}. {user}"}},
    )
    assert r.status_code == 200, r.text
    await _entry(api, contact, "lent", 500.0)
    assert sms[-1][1] == "Rohan, I lent you ₹500.00. Asha"

    current = (await api.get("/v1/ledger/sms-templates")).json()
    assert current["templates"]["lent"].startswith("{contact}, I lent")
    assert current["templates"]["settlement"] == current["defaults"]["settlement"]
    assert "remaining" in current["placeholders"]

    assert (await api.put("/v1/ledger/sms-templates", json={"templates": {"lent": ""}})).status_code == 200
    await _entry(api, contact, "lent", 500.0)
    assert "has recorded lending" in sms[-1][1]


@pytest.mark.parametrize(
    "templates",
    [{"lent": "Hi {password}"}, {"lent": "x" * 301}, {"nonsense": "Hi"}],
)
async def test_bad_sms_templates_are_rejected(api, contact, templates):
    assert (await api.put("/v1/ledger/sms-templates", json={"templates": templates})).status_code == 422


async def test_manual_reminder_uses_remaining_and_due_date(api, contact, sms, pushes):
    due = (NOW + timedelta(days=5))
    entry = await _entry(api, contact, "lent", 1000.0, due_date=due.isoformat(), send_sms=False)
    r = await api.post(f"/v1/ledger/{entry['_id']}/sms")
    assert r.status_code == 200, r.text
    assert "₹1,000.00 pending to repay Asha" in sms[-1][1]
    assert f"(due {due.strftime('%d %b %Y')})" in sms[-1][1]
    assert r.json()["sms_log"][-1]["type"] == "manual"


async def test_settlement_notifies_the_user(api, contact, sms, pushes):
    entry = await _entry(api, contact, "lent", 1000.0, send_sms=False)
    await api.post(f"/v1/ledger/{entry['_id']}/settle", params={"send_sms": False}, json={"amount": 400.0, "date": NOW.isoformat()})
    note = await Notification.find_one({"type": "settlement"})
    assert "Remaining: ₹600.00" in note.body
    assert note.payload["contact_id"] == str(contact.id)


# ── Contact import ──────────────────────────────────────────────────────


async def test_import_contacts_skips_bad_numbers_and_duplicates(api, contact):
    r = await api.post("/v1/contacts/import", json={"contacts": [
        {"name": "Meera", "phone": "+91 98765 11111"},
        {"name": "Meera again", "phone": "9876511111"},   # same number, other format
        {"name": "Rohan", "phone": "9876543210"},         # already a contact
        {"name": "Landline", "phone": "022 1234"},
        {"name": "Foreign", "phone": "+1 415 555 0100"},  # friends abroad are fine
        {"name": "Typo", "phone": "12"},
    ]})
    assert r.status_code == 200, r.text
    body = r.json()
    assert [c["name"] for c in body["created"]] == ["Meera", "Foreign"]
    assert body["created"][0]["phone"] == "+919876511111"
    assert body["created"][1]["phone"] == "+14155550100"
    assert body["created"][0]["auto_sms"] is True
    assert body["skipped_duplicate"] == 2 and body["skipped_invalid"] == 2


async def test_contact_ledger_exposes_each_entrys_sms_log(api, contact, sms, pushes):
    await _entry(api, contact)
    entries = (await api.get(f"/v1/contacts/{contact.id}/ledger")).json()["entries"]
    assert entries[0]["sms_log"][0]["status"] == "sent"
    assert "Rohan" in entries[0]["sms_log"][0]["message_preview"]


# ── Subscriptions ───────────────────────────────────────────────────────


def _sub_body(**overrides):
    return {
        "name": "Netflix", "amount": 649.0, "cycle": "monthly",
        "start_date": NOW.isoformat(), **overrides,
    }


async def test_new_subscription_defaults_to_7_3_1_reminders(api, account):
    r = await api.post("/v1/subscriptions/", json=_sub_body())
    assert r.status_code == 201, r.text
    assert r.json()["reminder_days"] == [7, 3, 1]


async def test_custom_reminder_days_are_kept_and_validated(api, account):
    r = await api.post("/v1/subscriptions/", json=_sub_body(reminder_days=[14, 2]))
    assert r.json()["reminder_days"] == [14, 2]
    assert (await api.post("/v1/subscriptions/", json=_sub_body(reminder_days=[0]))).status_code == 422


async def test_trial_starts_in_trial_status_and_bills_when_it_ends(api, account):
    ends = NOW + timedelta(days=14)
    r = await api.post("/v1/subscriptions/", json=_sub_body(is_trial=True, trial_end_date=ends.isoformat()))
    assert r.status_code == 201, r.text
    body = r.json()
    assert body["status"] == "trial" and body["is_trial"] is True
    assert body["next_billing_date"][:10] == ends.strftime("%Y-%m-%d")


async def test_trial_needs_an_end_date(api, account):
    assert (await api.post("/v1/subscriptions/", json=_sub_body(is_trial=True))).status_code == 422


async def test_trial_can_be_turned_on_and_off_by_editing(api, account):
    sub = (await api.post("/v1/subscriptions/", json=_sub_body())).json()
    ends = (NOW + timedelta(days=5)).isoformat()
    r = await api.put(f"/v1/subscriptions/{sub['_id']}", json={"is_trial": True, "trial_end_date": ends})
    assert r.status_code == 200, r.text
    assert r.json()["status"] == "trial"

    r = await api.put(f"/v1/subscriptions/{sub['_id']}", json={"is_trial": False})
    assert r.json()["status"] == "active" and r.json()["trial_end_date"] is None

    bad = await api.put(f"/v1/subscriptions/{sub['_id']}", json={"is_trial": True})
    assert bad.status_code == 422


@pytest.mark.parametrize("days", [0, -1])
async def test_bad_custom_cycle_cant_hang_the_server(api, account, days):
    # cycle_days=-1 used to loop forever working out the next billing date.
    r = await api.post("/v1/subscriptions/", json=_sub_body(
        cycle="custom", cycle_days=days, start_date=(NOW - timedelta(days=30)).isoformat()
    ))
    assert r.status_code == 422


async def test_custom_cycle_needs_days(api, account):
    assert (await api.post("/v1/subscriptions/", json=_sub_body(cycle="custom"))).status_code == 422


async def test_summary_has_burn_yearly_projection_priciest_and_due_this_week(api, account):
    await api.post("/v1/subscriptions/", json=_sub_body(name="Netflix", amount=600.0))
    await api.post("/v1/subscriptions/", json=_sub_body(name="Domain", amount=2400.0, cycle="yearly"))
    await api.post("/v1/subscriptions/", json=_sub_body(name="Gym", amount=1000.0))
    await api.post("/v1/subscriptions/", json=_sub_body(
        name="Trial", amount=9999.0, is_trial=True,
        trial_end_date=(NOW + timedelta(days=30)).isoformat(),
    ))
    far = await api.post("/v1/subscriptions/", json=_sub_body(
        name="Later", amount=1.0, next_billing_date=(NOW + timedelta(days=20)).isoformat()
    ))
    assert far.status_code == 201

    s = (await api.get("/v1/subscriptions/summary")).json()
    assert s["monthly_burn"] == 1801.0  # 600 + 200 + 1000 + 1; the trial isn't billed yet
    assert s["annual_projection"] == 21612.0
    assert s["most_expensive"]["name"] == "Gym"
    assert {d["name"] for d in s["due_this_week"]} == {"Netflix", "Domain", "Gym"}


async def test_summary_with_no_subscriptions(api, account):
    s = (await api.get("/v1/subscriptions/summary")).json()
    assert s["monthly_burn"] == 0 and s["most_expensive"] is None and s["due_this_week"] == []


async def test_status_change_and_other_users_cant_touch_it(api, account):
    sub = (await api.post("/v1/subscriptions/", json=_sub_body())).json()
    r = await api.patch(f"/v1/subscriptions/{sub['_id']}/status", json={"status": "paused"})
    assert r.json()["status"] == "paused"
    stored = await Subscription.get(sub["_id"])
    assert stored.status == SubscriptionStatus.PAUSED
    assert (await api.get("/v1/subscriptions/65e3b1234567890123456789")).status_code == 404
