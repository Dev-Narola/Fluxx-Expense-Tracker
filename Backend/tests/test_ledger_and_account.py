"""Endpoint tests (in-memory Mongo) for ledger SMS/delete and account endpoints."""
from __future__ import annotations

from datetime import datetime, timezone

import httpx
import pytest
from beanie import PydanticObjectId, init_beanie
from fastapi import FastAPI
from mongomock_motor import AsyncMongoMockClient

from app.core.limiter import limiter
from app.models import (
    Contact, Expense, ExpenseCategory, HiddenCategory, IncomeEntry, LedgerEntry,
    Subscription, User, Wallet, WalletTransaction,
)
from app.models.audit_log import AuditLog
from app.models.device_token import DeviceToken
from app.models.notification import Notification
from app.services.twilio_service import TwilioService
from app.utils.dependencies import get_current_user
from app.utils.security import get_password_hash


@pytest.fixture
async def env(monkeypatch):
    await init_beanie(
        database=AsyncMongoMockClient()["flux_test"],
        document_models=[
            User, Wallet, WalletTransaction, Expense, ExpenseCategory, HiddenCategory,
            Subscription, IncomeEntry, Contact, LedgerEntry, DeviceToken, Notification, AuditLog,
        ],
    )
    user = User(email="a@example.com", name="Asha", password_hash=get_password_hash("secret123"))
    await user.insert()
    wallet = Wallet(user_id=user.id, name="Cash", is_default=True)
    await wallet.insert()
    contact = Contact(user_id=user.id, name="Rohan", phone="9876543210")
    await contact.insert()

    sent = []

    async def fake_send(cls, to_phone, body):
        sent.append((to_phone, body))
        return {"ok": True, "sid": "SM1", "status": "queued", "error": None}

    monkeypatch.setattr(TwilioService, "send_sms", classmethod(fake_send))

    from app.routers import auth, income, ledger

    app = FastAPI()
    app.state.limiter = limiter
    app.include_router(ledger.router, prefix="/v1/ledger")
    app.include_router(auth.router, prefix="/v1/auth")
    app.include_router(income.router, prefix="/v1/income")
    app.dependency_overrides[get_current_user] = lambda: user
    client = httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://t")
    yield {"client": client, "user": user, "contact": contact, "sent": sent}
    await client.aclose()


async def _lend(client, contact_id, amount=1200.0, send_sms=True):
    r = await client.post("/v1/ledger", params={"send_sms": send_sms}, json={
        "contact_id": contact_id, "direction": "lent", "amount": amount,
        "date": datetime.now(timezone.utc).isoformat(), "reason": "Dinner",
    })
    assert r.status_code == 201, r.text
    return r.json()


async def test_lend_auto_sms_manual_sms_and_delete_reverses_everything(env):
    client, contact, sent = env["client"], env["contact"], env["sent"]
    entry = await _lend(client, str(contact.id))

    # Auto SMS went out to the +91 number with the PRD wording, and was logged.
    assert sent[0][0] == "+919876543210"
    assert "Asha has recorded lending ₹1,200.00 to you" in sent[0][1]
    stored = await LedgerEntry.get(entry["_id"])
    assert [s.type for s in stored.sms_log] == ["auto"]
    assert (await Contact.get(contact.id)).net_balance == 1200.0
    assert await WalletTransaction.find({"reference_id": stored.id}).count() == 1

    r = await client.post(f"/v1/ledger/{entry['_id']}/sms")
    assert r.status_code == 200, r.text
    assert "pending to repay Asha" in sent[1][1]
    assert [s["type"] for s in r.json()["sms_log"]] == ["auto", "manual"]

    r = await client.post(f"/v1/ledger/{entry['_id']}/settle", params={"send_sms": True}, json={
        "amount": 200.0, "date": datetime.now(timezone.utc).isoformat(),
    })
    assert r.status_code == 200, r.text
    assert "Remaining: ₹1,000.00" in sent[2][1]

    r = await client.delete(f"/v1/ledger/{entry['_id']}")
    assert r.status_code == 200, r.text
    assert await LedgerEntry.get(entry["_id"]) is None
    assert (await Contact.get(contact.id)).net_balance == 0.0
    assert await WalletTransaction.find({"reference_id": stored.id}).count() == 0


async def test_auto_sms_respects_user_preference(env):
    env["user"].notification_preferences.sms_delivery = False
    await _lend(env["client"], str(env["contact"].id))
    assert env["sent"] == []


async def test_no_twilio_sms_unless_client_opts_in(env):
    # The app sends send_sms=false and opens the native SMS composer instead.
    await _lend(env["client"], str(env["contact"].id), send_sms=False)
    assert env["sent"] == []


async def test_manual_sms_failure_is_logged_and_reported(env, monkeypatch):
    entry = await _lend(env["client"], str(env["contact"].id))

    async def failing(cls, to_phone, body):
        return {"ok": False, "sid": None, "status": None, "error": "not configured"}

    monkeypatch.setattr(TwilioService, "send_sms", classmethod(failing))
    r = await env["client"].post(f"/v1/ledger/{entry['_id']}/sms")
    assert r.status_code == 502
    stored = await LedgerEntry.get(entry["_id"])
    assert stored.sms_log[-1].status == "failed"


async def test_change_password(env):
    client = env["client"]
    r = await client.post("/v1/auth/change-password", json={"current_password": "wrong", "new_password": "newpass123"})
    assert r.status_code == 401
    r = await client.post("/v1/auth/change-password", json={"current_password": "secret123", "new_password": "newpass123"})
    assert r.status_code == 200, r.text


async def test_delete_account_requires_password_and_wipes_all_user_data(env):
    client, user = env["client"], env["user"]
    await _lend(client, str(env["contact"].id))
    other = User(email="b@example.com", name="Other")
    await other.insert()
    await Contact(user_id=other.id, name="Keep", phone="9000000000").insert()

    r = await client.request("DELETE", "/v1/auth/account", json={"password": "nope"})
    assert r.status_code == 401
    assert await User.get(user.id) is not None

    r = await client.request("DELETE", "/v1/auth/account", json={"password": "secret123"})
    assert r.status_code == 200, r.text
    assert await User.get(user.id) is None
    for model in (Wallet, WalletTransaction, Contact, LedgerEntry):
        assert await model.find({"user_id": user.id}).count() == 0
    assert await Contact.find({"user_id": other.id}).count() == 1


def test_new_users_have_no_placeholder_pin():
    assert User(email="c@example.com", name="C").pin_hash is None


async def test_export_all_data_contains_user_data_but_no_secrets(env):
    await _lend(env["client"], str(env["contact"].id))
    r = await env["client"].get("/v1/auth/export-data")
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["profile"]["email"] == "a@example.com"
    assert "password_hash" not in data["profile"] and "pin_hash" not in data["profile"]
    assert len(data["contacts"]) == 1 and len(data["ledger_entries"]) == 1
    assert len(data["wallet_transactions"]) == 1


async def test_income_partial_edit_and_delete_keep_wallet_in_sync(env):
    client = env["client"]
    r = await client.post("/v1/income/", json={
        "title": "Salary", "amount": 50000, "source": "salary",
        "date": datetime.now(timezone.utc).isoformat(),
    })
    assert r.status_code == 201, r.text
    income_id = r.json()["_id"]

    r = await client.put(f"/v1/income/{income_id}", json={"amount": 52000})
    assert r.status_code == 200, r.text
    assert r.json()["title"] == "Salary"  # untouched fields survive
    txn = await WalletTransaction.find_one({"reference_id": PydanticObjectId(income_id)})
    assert txn.amount == 52000

    r = await client.delete(f"/v1/income/{income_id}")
    assert r.status_code == 200
    assert await WalletTransaction.find({"user_id": env["user"].id}).count() == 0


async def test_refresh_and_logout_accept_token_in_body_and_legacy_query(env, monkeypatch):
    from app.routers import auth as auth_router
    from app.utils.jwt import create_refresh_token

    store = {}

    class FakeRedis:
        async def get(self, k):
            return store.get(k)

        async def setex(self, k, ttl, v):
            store[k] = v

    async def fake_get_redis():
        return FakeRedis()

    monkeypatch.setattr(auth_router, "get_redis", fake_get_redis)
    monkeypatch.setenv("JWT_SECRET_KEY", "test-secret")
    client = env["client"]

    token = create_refresh_token(subject=str(env["user"].id))
    r = await client.post("/v1/auth/refresh", json={"refresh_token": token})
    assert r.status_code == 200, r.text
    rotated = r.json()["refresh_token"]

    # The used token is now blacklisted (rotation).
    r = await client.post("/v1/auth/refresh", json={"refresh_token": token})
    assert r.status_code == 401

    # Older app builds still send it as a query parameter.
    r = await client.post("/v1/auth/logout", params={"refresh_token": rotated})
    assert r.status_code == 200
    assert f"blacklist:{rotated}" in store

    r = await client.post("/v1/auth/refresh")
    assert r.status_code == 422
