"""Expense, income, category and wallet routes through the real app, on mongomock."""
from __future__ import annotations

from datetime import datetime, timedelta, timezone
from io import BytesIO

from PIL import Image

from app.models import (
    Expense, ExpenseCategory, IncomeEntry, Notification, PaymentMethod, User, Wallet,
    WalletTransaction,
)
from app.services.cloudinary_service import MAX_BILL_BYTES, CloudinaryService, shrink_image

NOW = datetime.now(timezone.utc)


async def _category_id(name="Other"):
    return str((await ExpenseCategory.find_one(ExpenseCategory.name == name)).id)


async def _add(api, title="Lunch", amount=100.0, category=None, date=None, **extra):
    r = await api.post("/v1/expenses", json={
        "title": title,
        "amount": amount,
        "category_id": category or await _category_id(),
        "date": (date or NOW).isoformat(),
        "payment_method": extra.pop("payment_method", "upi"),
        **extra,
    })
    assert r.status_code == 201, r.text
    return r.json()


async def _balance(api):
    return (await api.get("/v1/wallet")).json()[0]["balance"]


# ── Create, edit, delete, restore ───────────────────────────────────────


async def test_expense_moves_the_balance_and_delete_restore_reverse_it(api, account, pushes):
    expense = await _add(api, amount=250.0)
    assert await _balance(api) == 9750.0

    assert (await api.delete(f"/v1/expenses/{expense['_id']}")).status_code == 200
    assert await _balance(api) == 10000.0

    deleted = (await api.get("/v1/expenses/deleted")).json()
    assert [e["_id"] for e in deleted] == [expense["_id"]]

    r = await api.post(f"/v1/expenses/{expense['_id']}/restore")  # crashed before wallet_id was stored
    assert r.status_code == 200, r.text
    assert await _balance(api) == 9750.0
    assert (await api.get("/v1/expenses/deleted")).json() == []


async def test_expense_older_than_30_days_is_not_offered_for_restore(api, account, pushes):
    user, _ = account
    expense = await _add(api)
    await api.delete(f"/v1/expenses/{expense['_id']}")
    stored = await Expense.get(expense["_id"])
    stored.deleted_at = NOW - timedelta(days=31)
    await stored.save()
    assert (await api.get("/v1/expenses/deleted")).json() == []


async def test_backdated_expense_counts_in_its_own_month(api, account, pushes):
    await _add(api, amount=300.0, date=NOW - timedelta(days=70))
    await _add(api, amount=50.0)
    wallet = (await api.get("/v1/wallet")).json()[0]
    assert wallet["spent"] == 50.0  # not 350


async def test_edit_syncs_the_wallet_and_saves_history(api, account, pushes):
    expense = await _add(api, amount=100.0, note="old")
    other = await _category_id("Food")

    r = await api.put(f"/v1/expenses/{expense['_id']}", json={
        "title": "Lunch", "amount": 150.0, "category_id": other,
        "date": NOW.isoformat(), "payment_method": "cash", "note": "new",
    })
    assert r.status_code == 200, r.text
    history = {h["changed_field"]: (h["old_value"], h["new_value"]) for h in r.json()["history"]}
    assert history["amount"] == (100.0, 150.0)
    assert history["note"] == ("old", "new")
    assert history["payment_method"] == ("upi", "cash")
    assert "title" not in history  # unchanged fields add nothing
    assert await _balance(api) == 9850.0


async def test_other_users_expense_is_invisible(api, account, pushes):
    stranger = User(email="s@example.com", name="S")
    await stranger.insert()
    theirs = Expense(
        user_id=stranger.id, title="x", amount=1.0, category_id=(await ExpenseCategory.find_one()).id,
        date=NOW, payment_method=PaymentMethod.CASH,
    )
    await theirs.insert()
    assert (await api.get(f"/v1/expenses/{theirs.id}")).status_code == 404
    assert (await api.delete(f"/v1/expenses/{theirs.id}")).status_code == 404


async def test_invalid_expense_input_is_rejected(api, account):
    category = await _category_id()
    base = {"title": "x", "amount": 1.0, "category_id": category, "date": NOW.isoformat()}
    for bad in ({"amount": -5}, {"amount": 0}, {"title": ""}, {"note": "x" * 201}):
        r = await api.post("/v1/expenses", json={**base, **bad})
        assert r.status_code == 422, bad
    r = await api.post("/v1/expenses", json={**base, "category_id": "65e3b1234567890123456789"})
    assert r.status_code == 422


# ── List filters ────────────────────────────────────────────────────────


async def test_expense_filters_search_and_sort(api, account, pushes):
    food = await _category_id("Food")
    await _add(api, "Pizza", 500.0, food, payment_method="card", note="Friday")
    await _add(api, "Taxi", 200.0, payment_method="cash")
    await _add(api, "Old Pizza", 900.0, food, payment_method="card", date=NOW - timedelta(days=40))

    async def titles(**params):
        r = await api.get("/v1/expenses", params=params)
        assert r.status_code == 200, r.text
        return [e["title"] for e in r.json()]

    assert await titles(category_id=food, sort="amount") == ["Pizza", "Old Pizza"]
    assert await titles(payment_method="cash") == ["Taxi"]
    assert await titles(min_amount=300, max_amount=600) == ["Pizza"]
    assert await titles(search="pizza", sort="-amount") == ["Old Pizza", "Pizza"]
    assert await titles(search="friday") == ["Pizza"]  # searches the note too
    assert await titles(search="(") == []  # not treated as a regex
    assert await titles(start_date=(NOW - timedelta(days=1)).isoformat(), sort="amount") == ["Taxi", "Pizza"]
    assert await titles(sort="-amount", limit=1, skip=1) == ["Pizza"]


async def test_transaction_feed_filters(api, account, pushes):
    food = await _category_id("Food")
    await _add(api, "Pizza", 500.0, food, payment_method="card")
    await _add(api, "Taxi", 200.0, payment_method="cash")
    await api.post("/v1/income/", json={
        "title": "Salary", "amount": 1000.0, "source": "salary", "date": NOW.isoformat(),
    })

    async def descriptions(**params):
        r = await api.get("/v1/wallet/transactions", params=params)
        assert r.status_code == 200, r.text
        return sorted(t["description"] for t in r.json())

    assert await descriptions(type="credit") == ["Income: Salary"]
    assert await descriptions(type="debit") == ["Expense: Pizza", "Expense: Taxi"]
    assert await descriptions(category_id=food) == ["Expense: Pizza"]
    assert await descriptions(payment_method="cash") == ["Expense: Taxi"]
    assert await descriptions(search="salary") == ["Income: Salary"]
    assert await descriptions(min_amount=400, max_amount=600) == ["Expense: Pizza"]


async def test_transactions_can_be_read_per_wallet(api, account, pushes):
    user, wallet = account
    second = Wallet(user_id=user.id, name="Cash")
    await second.insert()
    await _add(api, amount=10.0)

    assert (await api.get("/v1/wallet/transactions", params={"wallet_id": str(second.id)})).json() == []
    stranger = User(email="z@example.com", name="z")
    await stranger.insert()
    stranger_wallet = Wallet(user_id=stranger.id, name="x")
    await stranger_wallet.insert()
    r = await api.get("/v1/wallet/transactions", params={"wallet_id": str(stranger_wallet.id)})
    assert r.status_code == 404


# ── Recurring expenses ──────────────────────────────────────────────────


async def test_recurring_defaults_to_monthly_and_can_be_paused_and_cancelled(api, account, pushes):
    # The app sends is_recurring without a cycle, which used to mean it never repeated.
    expense = await _add(api, "Netflix", is_recurring=True)
    assert expense["recurrence"]["cycle"] == "monthly" and expense["recurrence"]["next_date"]

    listed = (await api.get("/v1/expenses/recurring")).json()
    assert [e["title"] for e in listed] == ["Netflix"]

    r = await api.patch(
        f"/v1/expenses/{expense['_id']}/recurrence", json={"is_active": False, "cycle": "weekly"}
    )
    assert r.json()["recurrence"]["is_active"] is False
    assert r.json()["recurrence"]["cycle"] == "weekly"

    r = await api.delete(f"/v1/expenses/{expense['_id']}/recurrence")
    assert r.json()["is_recurring"] is False and r.json()["recurrence"] is None
    assert (await api.get("/v1/expenses/recurring")).json() == []
    r = await api.patch(f"/v1/expenses/{expense['_id']}/recurrence", json={"is_active": True})
    assert r.status_code == 422


async def test_plain_edit_keeps_a_paused_schedule(api, account, pushes):
    expense = await _add(api, "Netflix", is_recurring=True, recurrence={"cycle": "yearly"})
    await api.patch(f"/v1/expenses/{expense['_id']}/recurrence", json={"is_active": False})
    r = await api.put(f"/v1/expenses/{expense['_id']}", json={
        "title": "Netflix HD", "amount": 200.0, "category_id": expense["category_id"],
        "date": NOW.isoformat(), "payment_method": "upi", "is_recurring": True,
    })
    assert r.json()["recurrence"]["is_active"] is False
    assert r.json()["recurrence"]["cycle"] == "yearly"


# ── Alerts fired by expenses ────────────────────────────────────────────


async def test_expense_can_trigger_low_balance_at_users_own_limit(api, account, pushes):
    user, _ = account
    r = await api.put("/v1/auth/update-profile", json={"low_balance_threshold": 9000})
    assert r.status_code == 200
    assert (await api.put("/v1/auth/update-profile", json={"low_balance_threshold": -1})).status_code == 422

    await _add(api, amount=500.0)
    assert await Notification.find_one({"type": "low_balance"}) is None
    await _add(api, amount=600.0)
    await _add(api, amount=100.0)
    assert await Notification.find({"type": "low_balance"}).count() == 1  # once a day
    assert (await api.get("/v1/wallet")).json()[0]["is_low"] is True


# ── Categories and budgets ──────────────────────────────────────────────


async def test_budget_can_be_set_on_a_default_category_for_this_user_only(api, account, pushes):
    user, _ = account
    food = await _category_id("Food")

    r = await api.put(f"/v1/categories/{food}/budget", json={"budget": 1000})
    assert r.status_code == 200, r.text
    assert r.json()["monthly_budget"] == 1000

    await _add(api, amount=850.0, category=food)
    listed = {c["name"]: c for c in (await api.get("/v1/categories", params={"summary": True})).json()}
    assert listed["Food"]["monthly_budget"] == 1000 and listed["Food"]["spent_amount"] == 850.0
    assert listed["Food"]["_id"] == food == listed["Food"]["id"]
    assert await Notification.find_one({"type": "budget_warning"}) is not None

    # The category document is shared, so other users must not see this budget.
    assert "monthly_budget" not in (await ExpenseCategory.get(food)).model_dump()

    assert (await api.put(f"/v1/categories/{food}/budget", json={"budget": 0})).json()["monthly_budget"] is None


async def test_default_category_rejects_rename_but_custom_one_is_editable(api, account):
    food = await _category_id("Food")
    assert (await api.put(f"/v1/categories/{food}", json={"name": "Grub"})).status_code == 403
    assert (await api.put(f"/v1/categories/{food}", json={"budget": 50})).status_code == 200

    r = await api.post("/v1/categories", json={"name": "Pets", "icon": "pets", "color": "#000", "budget": 200})
    assert r.status_code == 201 and r.json()["monthly_budget"] == 200
    custom = r.json()["_id"]
    assert (await api.put(f"/v1/categories/{custom}", json={"name": "Dogs"})).json()["name"] == "Dogs"


async def test_deleting_custom_category_moves_expenses_to_other(api, account, pushes):
    r = await api.post("/v1/categories", json={"name": "Pets", "icon": "pets", "color": "#000"})
    custom = r.json()["_id"]
    expense = await _add(api, category=custom)

    assert (await api.delete(f"/v1/categories/{custom}")).status_code == 200
    assert str((await Expense.get(expense["_id"])).category_id) == await _category_id("Other")


# ── Income ──────────────────────────────────────────────────────────────


async def test_income_edit_changes_any_field_and_syncs_the_wallet(api, account, pushes):
    r = await api.post("/v1/income/", json={
        "title": "Salary", "amount": 1000.0, "source": "salary", "date": NOW.isoformat(),
    })
    assert r.status_code == 201, r.text
    income_id = r.json()["_id"]
    assert await _balance(api) == 11000.0

    new_date = (NOW - timedelta(days=3)).isoformat()
    r = await api.put(f"/v1/income/{income_id}", json={
        "title": "Bonus", "amount": 2000.0, "source": "bonus", "date": new_date, "note": "Q3",
    })
    assert r.status_code == 200, r.text
    body = r.json()
    assert (body["title"], body["source"], body["note"]) == ("Bonus", "bonus", "Q3")
    assert await _balance(api) == 12000.0
    txn = await WalletTransaction.find_one({"reference_id": (await IncomeEntry.get(income_id)).id})
    assert txn.description == "Income: Bonus"
    assert txn.date.date() == (NOW - timedelta(days=3)).date()

    assert (await api.get(f"/v1/income/{income_id}")).json()["title"] == "Bonus"
    assert (await api.put(f"/v1/income/{income_id}", json={"amount": -1})).status_code == 422


async def test_recurring_salary_gets_a_next_date_and_can_be_stopped(api, account, pushes):
    r = await api.post("/v1/income/", json={
        "title": "Salary", "amount": 1000.0, "source": "salary",
        "date": "2026-01-31T10:00:00", "is_recurring": True, "recurrence_day": 31,
    })
    assert r.status_code == 201, r.text
    income = r.json()
    assert income["next_date"].startswith("2026-02-28")  # clamps to the short month

    listed = (await api.get("/v1/income/", params={"recurring": True})).json()
    assert [i["_id"] for i in listed] == [income["_id"]]

    r = await api.put(f"/v1/income/{income['_id']}", json={"is_recurring": False})
    assert r.json()["next_date"] is None and r.json()["recurrence_day"] is None

    bad_day = await api.post("/v1/income/", json={
        "title": "x", "amount": 1.0, "source": "other", "date": NOW.isoformat(),
        "is_recurring": True, "recurrence_day": 32,
    })
    assert bad_day.status_code == 422


# ── Wallet ──────────────────────────────────────────────────────────────


async def test_30_day_history_gives_real_closing_balances(api, account, pushes):
    await _add(api, amount=1000.0, date=NOW - timedelta(days=2))
    await _add(api, amount=500.0)

    history = (await api.get("/v1/wallet/history")).json()

    assert len(history) == 30
    assert history[-1] == {"date": NOW.strftime("%Y-%m-%d"), "balance": 8500.0}
    assert history[-2]["balance"] == 9000.0  # yesterday, before today's 500
    assert history[-3]["balance"] == 9000.0  # after the 1000 two days ago
    assert history[-4]["balance"] == 10000.0
    assert history[0]["balance"] == 10000.0


async def test_initial_balance_is_only_set_once(api, account):
    user, wallet = account
    r = await api.post("/v1/wallet/initial-balance", json={"initial_balance": 999})
    assert r.status_code == 201 and r.json()["id"] == str(wallet.id)
    assert await Wallet.find({"user_id": user.id}).count() == 1


async def test_wallet_type_is_validated(api, account):
    r = await api.post("/v1/wallet", json={"name": "x", "wallet_type": "bogus", "initial_balance": 1})
    assert r.status_code == 422


# ── Bill photos ─────────────────────────────────────────────────────────


def _noisy_jpeg(size=2400) -> bytes:
    import os

    image = Image.frombytes("RGB", (size, size), os.urandom(size * size * 3))
    out = BytesIO()
    image.save(out, format="JPEG", quality=95)
    return out.getvalue()


def test_bill_photo_over_800kb_is_shrunk_to_fit():
    big = _noisy_jpeg()
    assert len(big) > MAX_BILL_BYTES
    small = shrink_image(big)
    assert len(small) <= MAX_BILL_BYTES
    Image.open(BytesIO(small)).verify()  # still a valid image


def test_small_bill_photo_is_left_untouched():
    small = _noisy_jpeg(size=100)
    assert shrink_image(small) == small


async def test_removing_a_bill_clears_it_and_deletes_the_image(api, account, pushes, monkeypatch):
    removed = []

    async def fake_delete(cls, user_id, expense_id):
        removed.append(expense_id)

    monkeypatch.setattr(CloudinaryService, "delete_expense_bill", classmethod(fake_delete))
    expense = await _add(api)
    stored = await Expense.get(expense["_id"])
    stored.bill_url = stored.bill_thumbnail_url = "https://img"
    await stored.save()

    assert (await api.delete(f"/v1/expenses/{expense['_id']}/bill")).status_code == 200
    stored = await Expense.get(expense["_id"])
    assert stored.bill_url is None and stored.bill_thumbnail_url is None
    assert removed == [expense["_id"]]
