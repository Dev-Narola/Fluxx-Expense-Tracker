"""One user's whole journey against a real server, over real HTTP, with real login tokens.

Other tests skip login or lifespan startup. Only the database (mongomock), Redis and
outside services are stand-ins here, so this catches wiring mistakes they can't.
"""
from __future__ import annotations

import base64
import hashlib
import socket
import threading
import time
from datetime import datetime, timedelta, timezone
from io import BytesIO

import httpx
import pytest
import uvicorn
from jose import jwt
from mongomock_motor import AsyncMongoMockClient
from openpyxl import load_workbook

SIGNING_KEY = "sig_test_key"
NOW = datetime.now(timezone.utc)


class FakeRedis:
    def __init__(self):
        self.store = {}

    async def get(self, key):
        return self.store.get(key)

    async def setex(self, key, ttl, value):
        self.store[key] = value

    async def delete(self, *keys):
        for key in keys:
            self.store.pop(key, None)

    async def ping(self):
        return True

    async def close(self):
        pass


def _free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


@pytest.fixture
def server(monkeypatch):
    from app import main
    from app.core import redis as redis_module
    from app.core.limiter import limiter
    from app.routers import auth as auth_router
    from app.services import otp_service

    fake_redis = FakeRedis()

    async def get_fake_redis():
        return fake_redis

    async def no_op():
        return None

    def mongo_client(*_args, **_kwargs):
        client = AsyncMongoMockClient(tz_aware=True)

        class Admin:
            async def command(self, _name):
                return {"ok": 1}

        client.admin = Admin()
        return client

    monkeypatch.setattr(main, "AsyncIOMotorClient", mongo_client)
    monkeypatch.setattr(main, "init_redis", no_op)
    monkeypatch.setattr(main, "close_redis", no_op)
    monkeypatch.setattr(redis_module, "get_redis", get_fake_redis)
    monkeypatch.setattr(auth_router, "get_redis", get_fake_redis)
    monkeypatch.setattr(otp_service, "get_redis", get_fake_redis)
    monkeypatch.setenv("QSTASH_CURRENT_SIGNING_KEY", SIGNING_KEY)
    monkeypatch.delenv("QSTASH_NEXT_SIGNING_KEY", raising=False)
    monkeypatch.delenv("FIREBASE_CREDENTIALS_JSON", raising=False)
    limiter.reset()

    port = _free_port()
    url = f"http://127.0.0.1:{port}"
    monkeypatch.setenv("APP_URL", url)

    uv = uvicorn.Server(uvicorn.Config(main.create_app(), host="127.0.0.1", port=port, log_level="warning"))
    thread = threading.Thread(target=uv.run, daemon=True)
    thread.start()
    for _ in range(100):
        if uv.started:
            break
        time.sleep(0.05)
    assert uv.started, "server did not start"

    yield url, fake_redis

    uv.should_exit = True
    thread.join(timeout=5)


def _run_job(client: httpx.Client, url: str, name: str) -> dict:
    path = f"/internal/tasks/{name}"
    now = int(time.time())
    token = jwt.encode(
        {
            "iss": "Upstash", "sub": f"{url}{path}", "exp": now + 300, "nbf": now - 5, "iat": now,
            "jti": name,
            "body": base64.urlsafe_b64encode(hashlib.sha256(b"").digest()).decode().rstrip("="),
        },
        SIGNING_KEY,
        algorithm="HS256",
    )
    r = client.post(path, content=b"", headers={"Upstash-Signature": token})
    assert r.status_code == 200, f"{name}: {r.text}"
    return r.json()["result"]


def test_whole_user_journey(server):
    url, redis = server
    c = httpx.Client(base_url=url, timeout=20)

    def ok(response, code=200):
        assert response.status_code == code, f"{response.request.url}: {response.status_code} {response.text}"
        return response.json()

    # ── Server is up ────────────────────────────────────────────────
    assert ok(c.get("/health"))["status"] == "ok"
    assert c.get("/v1/wallet").status_code == 401
    assert c.post("/internal/tasks/process_subscriptions").status_code == 401

    # ── Sign up, verify, log in ─────────────────────────────────────
    email = "journey@example.com"
    password = "first@Pass1"
    assert c.post("/v1/auth/register", json={"email": email, "name": "Asha", "password": "weak"}).status_code == 422
    ok(c.post("/v1/auth/register", json={"email": email, "name": "Asha", "password": password}), 201)
    assert c.post("/v1/auth/login", json={"email": email, "password": password}).status_code == 403

    otp = redis.store[f"otp:verify_email:{email}"]
    ok(c.post("/v1/auth/verify-email", json={"email": email, "otp": otp}))

    login = c.post("/v1/auth/login", json={"email": email, "password": password})
    tokens = ok(login)
    assert "password_hash" not in login.text and "pin_hash" not in login.text
    c.headers["Authorization"] = f"Bearer {tokens['access_token']}"

    me = ok(c.get("/v1/auth/me"))
    assert me["has_pin"] is False and me["low_balance_threshold"] == 500.0

    # ── Onboarding: PIN and opening balance ─────────────────────────
    ok(c.post("/v1/auth/setup-pin", json={"pin": "1234"}))
    ok(c.post("/v1/auth/verify-pin", json={"pin": "1234"}))
    assert c.post("/v1/auth/setup-pin", json={"pin": "5678"}).status_code == 422
    ok(c.post("/v1/wallet/initial-balance", json={"initial_balance": 50000}), 201)
    wallet = ok(c.get("/v1/wallet"))[0]
    assert wallet["balance"] == 50000 and wallet["is_low"] is False

    # ── Categories and a budget on a default category ───────────────
    categories = {cat["name"]: cat["_id"] for cat in ok(c.get("/v1/categories"))}
    assert len(categories) == 8
    ok(c.put(f"/v1/categories/{categories['Food']}/budget", json={"budget": 1000}))

    # ── Expenses: add, filter, edit, delete, restore ────────────────
    expense = ok(c.post("/v1/expenses", json={
        "title": "Lunch", "amount": 850.0, "category_id": categories["Food"],
        "date": NOW.isoformat(), "payment_method": "upi", "note": "team",
    }), 201)
    ok(c.post("/v1/expenses", json={
        "title": "Netflix", "amount": 649.0, "category_id": categories["Entertainment"],
        "date": NOW.isoformat(), "payment_method": "card", "is_recurring": True,
    }), 201)
    assert [e["title"] for e in ok(c.get("/v1/expenses", params={"search": "lun"}))] == ["Lunch"]
    assert [e["title"] for e in ok(c.get("/v1/expenses/recurring"))] == ["Netflix"]
    assert ok(c.get("/v1/wallet"))[0]["balance"] == 50000 - 850 - 649

    edited = ok(c.put(f"/v1/expenses/{expense['_id']}", json={
        "title": "Team lunch", "amount": 900.0, "category_id": categories["Food"],
        "date": NOW.isoformat(), "payment_method": "upi",
    }))
    assert {h["changed_field"] for h in edited["history"]} >= {"title", "amount"}

    ok(c.delete(f"/v1/expenses/{expense['_id']}"))
    assert len(ok(c.get("/v1/expenses/deleted"))) == 1
    ok(c.post(f"/v1/expenses/{expense['_id']}/restore"))

    types = {n["type"] for n in ok(c.get("/v1/notifications"))["items"]}
    assert "budget_warning" in types  # 900 of 1000 is over 80%

    # ── Salary ──────────────────────────────────────────────────────
    salary = ok(c.post("/v1/income/", json={
        "title": "Salary", "amount": 60000.0, "source": "salary", "date": NOW.isoformat(),
        "is_recurring": True, "recurrence_day": 1,
    }), 201)
    assert salary["next_date"]
    assert ok(c.get(f"/v1/income/{salary['_id']}"))["title"] == "Salary"

    # ── Subscriptions with a trial ──────────────────────────────────
    ok(c.post("/v1/subscriptions/", json={
        "name": "Gym", "amount": 1000.0, "cycle": "monthly", "start_date": NOW.isoformat(),
        "next_billing_date": (NOW + timedelta(days=3)).isoformat(),
    }), 201)
    trial = ok(c.post("/v1/subscriptions/", json={
        "name": "Spotify", "amount": 119.0, "cycle": "monthly", "start_date": NOW.isoformat(),
        "is_trial": True, "trial_end_date": (NOW + timedelta(days=1)).isoformat(),
    }), 201)
    assert trial["status"] == "trial"
    summary = ok(c.get("/v1/subscriptions/summary"))
    assert summary["monthly_burn"] == 1000.0 and summary["most_expensive"]["name"] == "Gym"
    assert {d["name"] for d in summary["due_this_week"]} == {"Gym", "Spotify"}

    # ── Borrow and lend. Twilio isn't configured, so the SMS is logged as failed ─
    contact = ok(c.post("/v1/contacts", data={"name": "Rohan", "phone": "9876543210"}))
    assert contact["phone"] == "+919876543210" and contact["auto_sms"] is True
    balance_before = ok(c.get("/v1/wallet"))[0]["balance"]

    lent = ok(c.post("/v1/ledger", json={
        "contact_id": contact["_id"], "direction": "lent", "amount": 1000.0,
        "date": NOW.isoformat(), "reason": "Dinner",
    }), 201)
    borrowed = ok(c.post("/v1/ledger", json={
        "contact_id": contact["_id"], "direction": "borrowed", "amount": 400.0,
        "date": NOW.isoformat(), "add_to_wallet": True,
    }), 201)
    assert ok(c.get("/v1/wallet"))[0]["balance"] == balance_before - 1000 + 400

    ok(c.post(f"/v1/ledger/{lent['_id']}/settle", json={"amount": 250.0, "date": NOW.isoformat()}))
    edited_entry = ok(c.put(f"/v1/ledger/{borrowed['_id']}", json={"amount": 500.0}))
    assert edited_entry["remaining_amount"] == 500.0
    ledger = ok(c.get(f"/v1/contacts/{contact['_id']}/ledger"))
    assert ledger["summary"]["net_balance"] == 750 - 500
    log = next(e for e in ledger["entries"] if e["_id"] == lent["_id"])["sms_log"]
    assert log and log[0]["status"] == "failed"

    # ── The screens' data ───────────────────────────────────────────
    home = ok(c.get("/v1/analytics/home"))
    assert home["budget"]["has_budgets"] is True and home["top_categories"][0]["name"] == "Food"
    assert home["ledger"] == {"you_are_owed": 250.0, "you_owe": 0.0}  # one contact, so it nets out
    assert home["income_this_month"] == 60000.0
    assert len(ok(c.get("/v1/analytics/trends"))["trends"]) == 6
    assert ok(c.get("/v1/analytics/payment-methods"))["grand_total"] == 900 + 649
    assert ok(c.get("/v1/analytics/budget-status"))[0]["status"] == "warning"
    assert ok(c.get("/v1/analytics/subscriptions"))["by_cost"]
    assert ok(c.get(f"/v1/analytics/category-detail/{categories['Food']}"))["monthly_budget"] == 1000
    assert ok(c.get("/v1/analytics/insights")) == []
    assert ok(c.get("/v1/analytics/overview"))["total_income"] == 60000.0
    assert ok(c.get("/v1/analytics/daily"))["daily"]
    assert ok(c.get("/v1/analytics/by-category"))["categories"]
    assert len(ok(c.get("/v1/wallet/history"))) == 30
    assert ok(c.get("/v1/wallet/transactions", params={"type": "credit", "search": "salary"}))

    # ── Export downloads a real workbook ────────────────────────────
    r = c.post("/v1/export/transactions", json={
        "start_date": (NOW - timedelta(days=1)).strftime("%Y-%m-%d"),
        "end_date": (NOW + timedelta(days=1)).strftime("%Y-%m-%d"),
        "format": "excel",
    })
    assert r.status_code == 200, r.text
    assert len(load_workbook(BytesIO(r.content)).sheetnames) == 4

    # ── SMS detection and statement import ──────────────────────────
    sms = ok(c.post("/v1/imports/sms/parse", json={
        "sender": "VM-HDFCBK",
        "body": "Sent Rs.300.00 from HDFC Bank A/C *1234 to swiggy.in@axisbank. Ref 531234567890.",
        "received_at": datetime.now(timezone.utc).isoformat(),
    }))
    assert sms["is_transaction"] is True and sms["suggested_category"] == "Food"
    ok(c.post("/v1/expenses", json={
        "title": sms["title"], "amount": sms["amount"], "category_id": sms["suggested_category_id"],
        "date": sms["date"], "payment_method": sms["payment_method"], "external_id": sms["external_id"],
    }), 201)

    day = (NOW + timedelta(days=0)).strftime("%d/%m/%Y")
    statement = f"Bank,,,\nDate,Narration,Withdrawal Amt.,Deposit Amt.\n{day},UPI-ZOMATO-X@Y,450.00,\n{day},REFUND,,50.00\n"
    preview = ok(c.post(
        "/v1/imports/statement/preview", files={"file": ("s.csv", statement.encode(), "text/csv")}
    ))
    assert preview["summary"]["total"] == 2
    committed = ok(c.post("/v1/imports/commit", json={"source": "statement", "items": [
        {
            "type": i["type"], "title": i["title"], "amount": i["amount"], "date": i["date"],
            "category_id": i["suggested_category_id"], "payment_method": i["payment_method"],
            "note": i["note"], "external_id": i["external_id"],
        }
        for i in preview["items"]
    ]}))
    assert committed == {"created_expenses": 1, "created_income": 1, "skipped_duplicates": 0}

    # ── Every scheduled job runs through its signed route ───────────
    jobs = httpx.Client(base_url=url, timeout=20)
    for name in (
        "process_recurring_expenses", "process_recurring_income", "process_subscriptions",
        "process_due_reminders", "send_daily_summaries", "process_pending_notifications",
        "purge_deleted_expenses",
    ):
        _run_job(jobs, url, name)
    types = {n["type"] for n in ok(c.get("/v1/notifications"))["items"]}
    assert {"subscription_trial_ending", "subscription_reminder"} <= types
    assert ok(c.get("/v1/notifications/unread-count"))["unread_count"] > 0

    # ── Five wrong PINs start the cooldown, and even the right PIN waits ─
    for _ in range(4):
        assert c.post("/v1/auth/verify-pin", json={"pin": "0000"}).status_code == 401
    r = c.post("/v1/auth/verify-pin", json={"pin": "0000"})
    assert r.status_code == 429 and r.headers["retry-after"]
    assert c.post("/v1/auth/verify-pin", json={"pin": "1234"}).status_code == 429

    # ── Tokens: refresh rotates, logout revokes ─────────────────────
    refreshed = ok(c.post("/v1/auth/refresh", json={"refresh_token": tokens["refresh_token"]}))
    assert c.post("/v1/auth/refresh", json={"refresh_token": tokens["refresh_token"]}).status_code == 401
    ok(c.post("/v1/auth/logout", json={"refresh_token": refreshed["refresh_token"]}))
    assert c.post("/v1/auth/refresh", json={"refresh_token": refreshed["refresh_token"]}).status_code == 401

    # ── Full data export, then delete the account ───────────────────
    exported = ok(c.get("/v1/auth/export-data"))
    assert exported["expenses"] and "password_hash" not in exported["profile"]
    assert c.request("DELETE", "/v1/auth/account", json={"password": "wrong"}).status_code == 401
    ok(c.request("DELETE", "/v1/auth/account", json={"password": password}))
    assert c.get("/v1/auth/me").status_code == 401
