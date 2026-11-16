"""Bugs found reviewing the backend. Each test failed before its fix."""
from __future__ import annotations

import asyncio
from datetime import datetime, timedelta, timezone

import pytest

from app.background import jobs
from app.models import (
    Expense, ExpenseCategory, IncomeEntry, IncomeSource, PaymentMethod, RecurrenceCycle, User,
    WalletTransaction,
)
from app.models.expense import Recurrence
from app.services.sms_parser import parse_sms
from app.services.statement_parser import parse_statement

NOW = datetime.now(timezone.utc)
START_OF_TODAY = NOW.replace(hour=0, minute=0, second=0, microsecond=0)


# ── Scheduled money must land on its day, not the day after ─────────────


async def test_recurring_expense_due_later_today_runs_in_todays_job(account, pushes):
    # next_date keeps the time of day it was entered at, but the job runs at 00:00 UTC.
    user, wallet = account
    category = await ExpenseCategory.find_one(ExpenseCategory.name == "Other")
    await Expense(
        user_id=user.id, wallet_id=wallet.id, title="Rent", amount=10.0, category_id=category.id,
        date=NOW, payment_method=PaymentMethod.UPI, is_recurring=True,
        recurrence=Recurrence(cycle=RecurrenceCycle.MONTHLY, next_date=START_OF_TODAY + timedelta(hours=23)),
    ).insert()
    assert (await jobs.process_recurring_expenses())["created"] == 1


async def test_recurring_income_due_later_today_runs_in_todays_job(account, pushes):
    user, _ = account
    await IncomeEntry(
        user_id=user.id, title="Salary", amount=10.0, source=IncomeSource.SALARY, date=NOW,
        is_recurring=True, recurrence_day=1, next_date=START_OF_TODAY + timedelta(hours=23),
    ).insert()
    assert (await jobs.process_recurring_income())["created"] == 1


async def test_editing_a_recurring_salary_does_not_skip_a_month(api, account, pushes):
    r = await api.post("/v1/income/", json={
        "title": "Salary", "amount": 1000.0, "source": "salary", "date": NOW.isoformat(),
        "is_recurring": True, "recurrence_day": 28,
    })
    income = r.json()
    first_next = income["next_date"]

    # An edit form sends every field back, including the unchanged schedule.
    for amount in (1100.0, 1200.0):
        r = await api.put(f"/v1/income/{income['_id']}", json={
            "amount": amount, "is_recurring": True, "recurrence_day": 28,
        })
        assert r.json()["next_date"][:10] == first_next[:10]


# ── PIN lockout must hold under parallel guesses ────────────────────────


async def test_parallel_wrong_pins_are_all_counted(api, account):
    # Each request loads the user first, so read-then-save lost every count but one.
    user, _ = account
    stale_copies = [await User.get(user.id) for _ in range(4)]

    from starlette.requests import Request

    from app.services.pin_service import check_pin

    request = Request({"type": "http", "headers": [], "client": ("1.1.1.1", 1)})

    async def guess(copy):
        with pytest.raises(Exception):
            await check_pin(request, copy, "0000")

    await asyncio.gather(*(guess(copy) for copy in stale_copies))
    assert (await User.get(user.id)).pin_failed_attempts == 4


# ── Scheduled jobs and the health check through the real app ────────────


async def test_internal_route_really_runs_the_job(monkeypatch):
    """limiter.exempt wraps handlers, so make sure the coroutine still gets awaited."""
    import base64
    import hashlib
    import time

    import httpx
    from jose import jwt

    from app.main import create_app
    from app.routers import internal

    url = "http://test"
    key = "sig_key"
    monkeypatch.setenv("APP_URL", url)
    monkeypatch.setenv("QSTASH_CURRENT_SIGNING_KEY", key)
    monkeypatch.delenv("QSTASH_NEXT_SIGNING_KEY", raising=False)

    ran = []

    async def job(_payload):
        ran.append(True)
        return {"done": 1}

    monkeypatch.setitem(internal._TASK_REGISTRY, "process_subscriptions", job)
    path = "/internal/tasks/process_subscriptions"
    now = int(time.time())
    token = jwt.encode(
        {
            "iss": "Upstash", "sub": f"{url}{path}", "exp": now + 300, "nbf": now - 5, "iat": now,
            "jti": "m", "body": base64.urlsafe_b64encode(hashlib.sha256(b"").digest()).decode().rstrip("="),
        },
        key,
        algorithm="HS256",
    )
    client = httpx.AsyncClient(transport=httpx.ASGITransport(app=create_app()), base_url=url)
    r = await client.post(path, content=b"", headers={"Upstash-Signature": token})

    assert r.status_code == 200, r.text
    assert r.json() == {"ok": True, "result": {"done": 1}}
    assert ran == [True]


async def test_health_is_not_rate_limited_and_hides_errors(account):
    import httpx

    from app.core.limiter import limiter
    from app.main import create_app

    class Admin:
        healthy = True

        async def command(self, name):
            if not self.healthy:
                raise RuntimeError("mongodb+srv://user:secret@cluster unreachable")
            return {"ok": 1}

    class Client:
        admin = Admin()

    limiter.reset()
    app = create_app()
    app.state.mongodb_client = Client()
    client = httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://test")

    codes = [(await client.get("/health")).status_code for _ in range(120)]
    assert set(codes) == {200}

    Client.admin.healthy = False
    r = await client.get("/health")
    assert r.status_code == 503 and "secret" not in r.text


# ── Statements ──────────────────────────────────────────────────────────


def test_particulars_column_is_recognised():
    # The column cleaner stripped "rs" out of any word, turning it into "particula".
    csv_text = "Date,Particulars,Debit,Credit\n05/10/2026,UPI/DR/123/ZOMATO/HDFC,450,\n"
    [line] = parse_statement("s.csv", csv_text.encode())
    assert line["title"] == "Zomato" and "ZOMATO" in line["note"]


def test_dates_with_a_time_are_not_dropped():
    csv_text = "Txn Date,Details,Debit,Credit\n05/10/2026 14:32:11,TEA,20,\n06-Oct-2026 09:00,COFFEE,30,\n"
    tea, coffee = parse_statement("s.csv", csv_text.encode())
    assert tea["date"] == datetime(2026, 10, 5) and coffee["date"] == datetime(2026, 10, 6)


async def test_imported_lines_stay_linked_to_their_wallet_entry(api, account, pushes):
    """Deleting an imported expense has to give the money back, and the chosen category sticks."""
    account[1].initial_balance_set_at = datetime(2026, 1, 1, tzinfo=timezone.utc)
    await account[1].save()
    food = await ExpenseCategory.find_one(ExpenseCategory.name == "Food")
    r = await api.post("/v1/imports/commit", json={"source": "statement", "items": [{
        "type": "expense", "title": "Whatever", "amount": 100.0, "date": NOW.isoformat(),
        "category_id": str(food.id), "external_id": "e" * 64,
    }]})
    assert r.status_code == 200, r.text
    expense = await Expense.find_one({"external_id": "e" * 64})
    assert expense.category_id == food.id
    assert await WalletTransaction.find({"reference_id": expense.id}).count() == 1

    assert (await api.get("/v1/wallet")).json()[0]["balance"] == 9900.0
    await api.delete(f"/v1/expenses/{expense.id}")
    assert (await api.get("/v1/wallet")).json()[0]["balance"] == 10000.0


# ── SMS: Indian promotional texts are full of money words ───────────────


@pytest.mark.parametrize(
    "body",
    [
        "Flat Rs 200 cashback on your next recharge! Click https://x.co to claim.",
        "Get Rs 500 off on purchase above Rs 999. Shop now, offer valid till Sunday.",
        "Hurry! Rs 100 voucher for your next payment of Rs 1000. T&C apply.",
    ],
)
def test_promotions_with_money_words_are_not_transactions(body):
    parsed = parse_sms("VM-PAYTMB", body, datetime(2026, 11, 5))
    assert parsed.is_transaction is False and parsed.reason == "promotional"


def test_real_transaction_with_a_promotional_footer_still_counts():
    body = "Rs 500 debited from a/c xx1234 at SWIGGY. Get offers at bank.in/offers"
    parsed = parse_sms("VM-HDFCBK", body, datetime(2026, 11, 5))
    assert parsed.is_transaction is True and parsed.amount == 500.0


# ── Accounts ────────────────────────────────────────────────────────────


async def test_verify_email_does_not_reveal_whether_an_account_exists(api, account, monkeypatch):
    from app.services.otp_service import OTPService

    async def wrong(cls, *args, **kwargs):
        return False

    monkeypatch.setattr(OTPService, "verify_otp", classmethod(wrong))
    user, _ = account
    user.is_email_verified = False
    await user.save()

    unknown = await api.post("/v1/auth/verify-email", json={"email": "nobody@example.com", "otp": "1"})
    known = await api.post("/v1/auth/verify-email", json={"email": "a@example.com", "otp": "1"})
    assert unknown.status_code == known.status_code == 400
    assert unknown.json() == known.json()


async def test_preview_of_a_big_statement_stays_quick(api, account, pushes):
    """One server process handles everyone, so comparing every line to every expense stalls it."""
    import time

    user, _ = account
    category = await ExpenseCategory.find_one(ExpenseCategory.name == "Other")
    await Expense.insert_many([
        Expense(
            user_id=user.id, title="x", amount=float(i), category_id=category.id,
            date=NOW - timedelta(days=i % 300), payment_method=PaymentMethod.CASH,
        )
        for i in range(3000)
    ])
    rows = ["Date,Details,Debit,Credit"] + [
        f"{(NOW - timedelta(days=i % 300)):%d/%m/%Y},LINE {i},{i + 1},"  for i in range(3000)
    ]

    started = time.perf_counter()
    r = await api.post(
        "/v1/imports/statement/preview", files={"file": ("s.csv", "\n".join(rows).encode(), "text/csv")}
    )
    assert r.status_code == 200, r.text
    assert time.perf_counter() - started < 8


async def test_editing_a_paused_trial_does_not_restart_it(api, account):
    ends = (NOW + timedelta(days=10)).isoformat()
    sub = (await api.post("/v1/subscriptions/", json={
        "name": "Trial", "amount": 100.0, "cycle": "monthly", "start_date": NOW.isoformat(),
        "is_trial": True, "trial_end_date": ends,
    })).json()
    await api.patch(f"/v1/subscriptions/{sub['_id']}/status", json={"status": "paused"})

    r = await api.put(f"/v1/subscriptions/{sub['_id']}", json={"amount": 200.0})
    assert r.json()["status"] == "paused" and r.json()["amount"] == 200.0


@pytest.mark.parametrize("params", [{"month": 13}, {"month": 1, "year": 99999}])
async def test_bad_month_is_a_client_error_not_a_crash(api, account, params):
    assert (await api.get("/v1/analytics/overview", params=params)).status_code == 422


async def test_corrupt_bill_image_is_rejected_cleanly(api, account, pushes, monkeypatch):
    from app.services.cloudinary_service import CloudinaryService

    monkeypatch.setattr(CloudinaryService, "_ensure_configured", classmethod(lambda cls: None))
    category = await ExpenseCategory.find_one(ExpenseCategory.name == "Other")
    expense = (await api.post("/v1/expenses", json={
        "title": "x", "amount": 1.0, "category_id": str(category.id),
        "date": NOW.isoformat(), "payment_method": "upi",
    })).json()

    r = await api.post(
        f"/v1/expenses/{expense['_id']}/bill",
        files={"file": ("bill.jpg", b"not really an image" * 60000, "image/jpeg")},
    )
    assert r.status_code == 400 and "readable image" in r.text
