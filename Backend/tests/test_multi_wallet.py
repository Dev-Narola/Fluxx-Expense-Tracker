"""Several wallets: money lands in the one the user picks, and edits can move it."""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

import httpx

from app.background import jobs
from app.models import (
    Contact, ExpenseCategory, IncomeEntry, IncomeSource, Subscription, SubscriptionCycle, User, Wallet,
)
from app.services.qstash_schedules import SCHEDULES, register_schedules

NOW = datetime.now(timezone.utc)


async def _cash_wallet(api, balance=500.0):
    r = await api.post("/v1/wallet", json={
        "name": "Cash", "wallet_type": "cash", "initial_balance": balance,
    })
    assert r.status_code == 201, r.text
    return r.json()["id"]


async def _balances(api):
    return {w["name"]: w["balance"] for w in (await api.get("/v1/wallet")).json()}


async def _expense(api, wallet_id=None, amount=100.0):
    category = await ExpenseCategory.find_one(ExpenseCategory.name == "Other")
    body = {
        "title": "Tea", "amount": amount, "category_id": str(category.id),
        "date": NOW.isoformat(), "payment_method": "cash",
    }
    if wallet_id:
        body["wallet_id"] = wallet_id
    return await api.post("/v1/expenses", json=body)


async def test_expense_is_paid_from_the_chosen_wallet_and_an_edit_can_move_it(api, account, pushes):
    _, main = account
    cash = await _cash_wallet(api)

    r = await _expense(api, cash)
    assert r.status_code == 201, r.text
    assert await _balances(api) == {"Main": 10000.0, "Cash": 400.0}

    expense = r.json()
    r = await api.put(f"/v1/expenses/{expense['_id']}", json={
        "title": "Tea", "amount": 100.0, "category_id": expense["category_id"],
        "date": NOW.isoformat(), "payment_method": "cash", "wallet_id": str(main.id),
    })
    assert r.status_code == 200, r.text
    assert await _balances(api) == {"Main": 9900.0, "Cash": 500.0}

    # Without a wallet it still goes to the default one.
    assert (await _expense(api)).status_code == 201
    assert (await _balances(api))["Main"] == 9800.0


async def test_someone_elses_or_a_bad_wallet_is_refused_and_nothing_is_saved(api, account, pushes):
    stranger = User(email="s@example.com", name="S", password_hash="x")
    await stranger.insert()
    theirs = Wallet(user_id=stranger.id, name="Theirs", is_default=True)
    await theirs.insert()

    assert (await _expense(api, str(theirs.id))).status_code == 404
    assert (await _expense(api, "not-an-id")).status_code == 422
    assert (await api.get("/v1/expenses")).json() == []
    assert (await api.put(f"/v1/wallet/{theirs.id}", json={"name": "Mine"})).status_code == 404


async def test_income_goes_to_the_chosen_wallet_and_the_monthly_salary_follows_it(api, account, pushes):
    user, main = account
    cash = await _cash_wallet(api)

    r = await api.post("/v1/income/", json={
        "title": "Tips", "amount": 300.0, "source": "other", "date": NOW.isoformat(), "wallet_id": cash,
    })
    assert r.status_code == 201, r.text
    assert await _balances(api) == {"Main": 10000.0, "Cash": 800.0}

    r = await api.put(f"/v1/income/{r.json()['_id']}", json={"wallet_id": str(main.id)})
    assert r.status_code == 200, r.text
    assert await _balances(api) == {"Main": 10300.0, "Cash": 500.0}

    await IncomeEntry(
        user_id=user.id, title="Salary", amount=1000.0, source=IncomeSource.SALARY, date=NOW,
        wallet_id=(await Wallet.get(cash)).id,
        is_recurring=True, recurrence_day=1, next_date=NOW - timedelta(hours=1),
    ).insert()
    assert (await jobs.process_recurring_income())["created"] == 1
    assert (await _balances(api))["Cash"] == 1500.0


async def test_lending_uses_the_chosen_wallet_and_repayment_returns_to_it(api, account, pushes):
    user, main = account
    cash = await _cash_wallet(api)
    contact = Contact(user_id=user.id, name="Ravi", phone="+919876500000", auto_sms=False)
    await contact.insert()

    r = await api.post("/v1/ledger?send_sms=false", json={
        "contact_id": str(contact.id), "direction": "lent", "amount": 200.0,
        "date": NOW.isoformat(), "wallet_id": cash,
    })
    assert r.status_code == 201, r.text
    assert await _balances(api) == {"Main": 10000.0, "Cash": 300.0}
    entry_id = r.json()["_id"]

    # No wallet given: the repayment goes back to the wallet the loan came from.
    r = await api.post(f"/v1/ledger/{entry_id}/settle?send_sms=false", json={
        "amount": 50.0, "date": NOW.isoformat(),
    })
    assert r.status_code == 200, r.text
    assert await _balances(api) == {"Main": 10000.0, "Cash": 350.0}

    # Or to a wallet the user picks.
    r = await api.post(f"/v1/ledger/{entry_id}/settle?send_sms=false", json={
        "amount": 50.0, "date": NOW.isoformat(), "wallet_id": str(main.id),
    })
    assert r.status_code == 200, r.text
    assert await _balances(api) == {"Main": 10050.0, "Cash": 350.0}


async def test_a_wallet_can_be_renamed_and_left_out_of_net_worth(api, account, pushes):
    cash = await _cash_wallet(api)
    r = await api.put(f"/v1/wallet/{cash}", json={"name": "Pocket", "include_in_net_worth": False})
    assert r.status_code == 200, r.text
    wallet = next(w for w in (await api.get("/v1/wallet")).json() if w["id"] == cash)
    assert wallet["name"] == "Pocket" and wallet["include_in_net_worth"] is False and wallet["type"] == "cash"

    r = await api.put(f"/v1/wallet/{cash}", json={"name": ""})
    assert r.status_code == 422


async def test_adjusting_a_chosen_wallet_leaves_the_others_alone(api, account, pushes):
    cash = await _cash_wallet(api)
    r = await api.put("/v1/wallet/adjust", json={
        "new_balance": 50.0, "pin": "1234", "reason": "Counted", "wallet_id": cash,
    })
    assert r.status_code == 200, r.text
    assert await _balances(api) == {"Main": 10000.0, "Cash": 50.0}


async def test_statement_lines_are_imported_into_the_chosen_wallet(api, account, pushes):
    cash = await _cash_wallet(api)
    r = await api.post("/v1/imports/commit", json={
        "source": "statement",
        "wallet_id": cash,
        "items": [{
            # After the wallet opened: older lines are history and don't move the balance.
            "type": "income", "title": "Refund", "amount": 120.0,
            "date": datetime.now(timezone.utc).isoformat(), "external_id": "statement-line-0001",
        }],
    })
    assert r.status_code == 200, r.text
    assert await _balances(api) == {"Main": 10000.0, "Cash": 620.0}


async def test_a_subscription_is_billed_from_its_own_wallet(api, account, pushes):
    user, _ = account
    cash = await _cash_wallet(api)
    r = await api.post("/v1/subscriptions/", json={
        "name": "Gym", "amount": 100.0, "cycle": "monthly",
        "start_date": NOW.isoformat(), "wallet_id": cash,
    })
    assert r.status_code == 201, r.text
    sub = await Subscription.get(r.json()["_id"])
    sub.next_billing_date = NOW - timedelta(hours=1)
    await sub.save()

    assert (await jobs.process_subscriptions())["billed"] == 1
    assert await _balances(api) == {"Main": 10000.0, "Cash": 400.0}


async def test_a_ledger_entry_reports_its_wallet(api, account, pushes):
    user, _ = account
    cash = await _cash_wallet(api)
    contact = Contact(user_id=user.id, name="Ravi", phone="+919876500001", auto_sms=False)
    await contact.insert()
    r = await api.post("/v1/ledger?send_sms=false", json={
        "contact_id": str(contact.id), "direction": "lent", "amount": 10.0,
        "date": NOW.isoformat(), "wallet_id": cash,
    })
    assert r.json()["wallet_id"] == cash


async def test_schedules_are_registered_with_qstash():
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(request)
        return httpx.Response(201, json={"scheduleId": "x"})

    count = await register_schedules("tok", "https://api.example.com/", httpx.MockTransport(handler))

    assert count == len(SCHEDULES) == 7
    first = calls[0]
    assert first.headers["Authorization"] == "Bearer tok"
    assert first.url.path == "/v2/schedules/https://api.example.com/internal/tasks/process_recurring_expenses"
    assert {c.headers["Upstash-Schedule-Id"] for c in calls} == {s["schedule_id"] for s in SCHEDULES}
