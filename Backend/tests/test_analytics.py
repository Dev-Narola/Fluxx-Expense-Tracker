"""Analytics routes through the real app.

The Trends tab and category detail used to crash on every call, subtracting an
aware date from a naive one, so these run the routes rather than just helpers.
"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

from dateutil.relativedelta import relativedelta

from app.models import (
    Contact, Expense, ExpenseCategory, IncomeEntry, IncomeSource, PaymentMethod, Subscription,
    SubscriptionCycle, WalletTransaction, WalletTransactionSource, WalletTransactionType,
)

NOW = datetime.now(timezone.utc).replace(hour=12, minute=0, second=0, microsecond=0)


async def _cat(name):
    return await ExpenseCategory.find_one(ExpenseCategory.name == name)


async def _spend(user, amount, category, when=NOW, method=PaymentMethod.UPI, title="x", wallet=None):
    expense = Expense(
        user_id=user.id, wallet_id=wallet.id if wallet else None, title=title, amount=amount,
        category_id=category.id, date=when, payment_method=method,
    )
    await expense.insert()
    if wallet:
        await WalletTransaction(
            user_id=user.id, wallet_id=wallet.id, type=WalletTransactionType.DEBIT,
            source=WalletTransactionSource.EXPENSE, reference_id=expense.id, amount=amount,
            date=when, description=title,
        ).insert()
    return expense


async def test_trends_works_and_has_weekday_and_per_category_change(api, account):
    user, _ = account
    food, bills = await _cat("Food"), await _cat("Bills")
    last_month = NOW - relativedelta(months=1)
    await _spend(user, 300.0, food)
    await _spend(user, 100.0, food, last_month)
    await _spend(user, 50.0, bills)
    await _spend(user, 200.0, bills, last_month)
    await IncomeEntry(user_id=user.id, title="s", amount=9000.0, source=IncomeSource.SALARY, date=NOW).insert()

    r = await api.get("/v1/analytics/trends")

    assert r.status_code == 200, r.text
    body = r.json()
    assert len(body["trends"]) == 6
    assert body["trends"][-1]["expenses"] == 350.0 and body["trends"][-1]["income"] == 9000.0
    assert body["trends"][-2]["expenses"] == 300.0
    assert body["overall_change_pct"] == 16.7

    by_name = {c["name"]: c for c in body["category_trends"]}
    assert by_name["Food"]["change_pct"] == 200.0 and by_name["Food"]["is_up"] is True
    assert by_name["Bills"]["change_pct"] == -75.0 and by_name["Bills"]["is_up"] is False

    weekday = body["highest_spend_weekday"]
    assert weekday["day"] in ("Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday")
    assert weekday["total"] >= 300.0


async def test_highest_spend_weekday_is_the_right_day(api, account):
    user, _ = account
    food = await _cat("Food")
    # Thursday 2 weeks ago is always inside the window.
    days_since_thursday = (NOW.weekday() - 3) % 7
    thursday = NOW - timedelta(days=days_since_thursday + 14)
    await _spend(user, 900.0, food, thursday)
    await _spend(user, 10.0, food, thursday + timedelta(days=1))

    assert (await api.get("/v1/analytics/trends")).json()["highest_spend_weekday"]["day"] == "Thursday"


async def test_trends_with_no_data(api, account):
    body = (await api.get("/v1/analytics/trends")).json()
    assert body["highest_spend_weekday"] is None and body["category_trends"] == []
    assert body["average_daily_spend"] == 0


async def test_payment_method_breakdown(api, account):
    user, _ = account
    food = await _cat("Food")
    await _spend(user, 300.0, food, method=PaymentMethod.UPI)
    await _spend(user, 100.0, food, method=PaymentMethod.CASH)
    await _spend(user, 999.0, food, NOW - relativedelta(months=2), PaymentMethod.CARD)

    body = (await api.get("/v1/analytics/payment-methods")).json()
    assert body["grand_total"] == 400.0
    assert body["methods"][0] == {"method": "upi", "total": 300.0, "count": 1, "percentage": 75.0}


async def test_overview_and_categories_accept_a_custom_range(api, account):
    user, _ = account
    food = await _cat("Food")
    await _spend(user, 100.0, food, datetime(2026, 3, 10, 12, tzinfo=timezone.utc))
    await _spend(user, 200.0, food, datetime(2026, 3, 12, 23, tzinfo=timezone.utc))  # last day counts
    await _spend(user, 400.0, food, datetime(2026, 3, 13, 1, tzinfo=timezone.utc))
    await _spend(user, 50.0, food, datetime(2026, 3, 7, 12, tzinfo=timezone.utc))  # previous period

    params = {"start_date": "2026-03-10T00:00:00", "end_date": "2026-03-12T00:00:00"}
    body = (await api.get("/v1/analytics/overview", params=params)).json()
    assert body["total_spent"] == 300.0 and body["prev_month_spent"] == 50.0
    assert (await api.get("/v1/analytics/by-category", params=params)).json()["grand_total"] == 300.0
    bad = {"start_date": "2026-03-12T00:00:00", "end_date": "2026-03-10T00:00:00"}
    assert (await api.get("/v1/analytics/overview", params=bad)).status_code == 400


async def test_overview_by_month_still_works(api, account):
    user, _ = account
    food = await _cat("Food")
    await _spend(user, 100.0, food, datetime(2026, 1, 15, tzinfo=timezone.utc))
    await _spend(user, 50.0, food, datetime(2025, 12, 15, tzinfo=timezone.utc))
    body = (await api.get("/v1/analytics/overview", params={"month": 1, "year": 2026})).json()
    assert body["total_spent"] == 100.0 and body["prev_month_spent"] == 50.0 and body["change_pct"] == 100.0


async def test_by_category_and_daily_shape_is_what_the_app_reads(api, account):
    user, _ = account
    food = await _cat("Food")
    await _spend(user, 100.0, food)
    categories = (await api.get("/v1/analytics/by-category")).json()["categories"]
    assert categories[0]["name"] == "Food" and categories[0]["percentage"] == 100.0
    daily = (await api.get("/v1/analytics/daily")).json()["daily"]
    assert daily == [{"day": NOW.day, "total": 100.0, "count": 1}]


async def test_category_detail_shows_real_budget_not_a_made_up_one(api, account):
    user, _ = account
    food = await _cat("Food")
    await _spend(user, 100.0, food)

    r = await api.get(f"/v1/analytics/category-detail/{food.id}")
    assert r.status_code == 200, r.text
    assert r.json()["monthly_budget"] is None  # used to invent 5000
    assert r.json()["current_month_total"] == 100.0
    assert len(r.json()["monthly_history"]) == NOW.day

    await api.put(f"/v1/categories/{food.id}/budget", json={"budget": 700})
    assert (await api.get(f"/v1/analytics/category-detail/{food.id}")).json()["monthly_budget"] == 700

    missing = await api.get("/v1/analytics/category-detail/65e3b1234567890123456789")
    assert missing.status_code == 404


async def test_budget_status_classifies_each_category(api, account):
    user, _ = account
    food, bills, health = await _cat("Food"), await _cat("Bills"), await _cat("Health")
    user.category_budgets = {str(food.id): 100.0, str(bills.id): 100.0, str(health.id): 100.0}
    await _spend(user, 120.0, food)
    await _spend(user, 85.0, bills)
    await _spend(user, 10.0, health)

    rows = (await api.get("/v1/analytics/budget-status")).json()
    assert [(r["name"], r["status"]) for r in rows] == [
        ("Food", "exceeded"), ("Bills", "warning"), ("Health", "ok"),
    ]


async def test_home_summary_has_everything_the_home_screen_needs(api, account):
    user, wallet = account
    food, bills, health, other = await _cat("Food"), await _cat("Bills"), await _cat("Health"), await _cat("Other")
    user.category_budgets = {str(food.id): 1000.0}
    for amount, category in ((500.0, food), (300.0, bills), (200.0, health), (100.0, other)):
        await _spend(user, amount, category, wallet=wallet)
    for i in range(3):
        await _spend(user, 1.0, other, NOW - timedelta(days=40 + i), wallet=wallet)
    await Subscription(
        user_id=user.id, name="Gym", amount=1200.0, cycle=SubscriptionCycle.YEARLY,
        start_date=NOW, next_billing_date=NOW,
    ).insert()
    await Contact(user_id=user.id, name="A", phone="+919000000001", net_balance=700.0).insert()
    await Contact(user_id=user.id, name="B", phone="+919000000002", net_balance=-200.0).insert()

    r = await api.get("/v1/analytics/home")

    assert r.status_code == 200, r.text
    body = r.json()
    assert body["balance"] == 10000.0 - 1103.0
    assert body["spent_this_month"] == 1100.0
    assert body["is_low_balance"] is False and body["low_balance_threshold"] == 500.0
    assert body["budget"] == {"total_budget": 1000.0, "spent": 500.0, "percentage": 50.0, "has_budgets": True}
    assert body["subscription_monthly_burn"] == 100.0
    assert body["ledger"] == {"you_are_owed": 700.0, "you_owe": 200.0}
    assert [c["name"] for c in body["top_categories"]] == ["Food", "Bills", "Health"]
    assert len(body["recent_transactions"]) == 5
    assert body["recent_transactions"][0]["_id"]


async def test_home_summary_for_a_brand_new_user(api, account):
    body = (await api.get("/v1/analytics/home")).json()
    assert body["balance"] == 10000.0
    assert body["budget"]["has_budgets"] is False
    assert body["top_categories"] == [] and body["recent_transactions"] == []


async def test_subscription_tab_has_timeline_cost_order_and_calendar(api, account):
    user, wallet = account
    tomorrow = NOW + timedelta(days=1)
    await Subscription(
        user_id=user.id, name="Weekly", amount=100.0, cycle=SubscriptionCycle.WEEKLY,
        start_date=NOW, next_billing_date=tomorrow,
    ).insert()
    await Subscription(
        user_id=user.id, name="Yearly", amount=12000.0, cycle=SubscriptionCycle.YEARLY,
        start_date=NOW, next_billing_date=tomorrow,
    ).insert()
    await Subscription(
        user_id=user.id, name="Paused", amount=1.0, cycle=SubscriptionCycle.MONTHLY,
        start_date=NOW, next_billing_date=tomorrow, status="paused",
    ).insert()
    await WalletTransaction(
        user_id=user.id, wallet_id=wallet.id, type=WalletTransactionType.DEBIT,
        source=WalletTransactionSource.SUBSCRIPTION, amount=649.0, date=NOW,
    ).insert()

    r = await api.get("/v1/analytics/subscriptions")

    assert r.status_code == 200, r.text
    body = r.json()
    assert len(body["timeline"]) == 6 and body["timeline"][-1]["total"] == 649.0
    assert [s["name"] for s in body["by_cost"]] == ["Yearly", "Weekly"]
    assert body["monthly_total"] == round(1000.0 + 100.0 * 52 / 12, 2)
    weekly_dates = [e["date"] for e in body["renewals"] if e["name"] == "Weekly"]
    assert len(weekly_dates) == 9 and weekly_dates == sorted(weekly_dates)
    assert [e["name"] for e in body["renewals"]].count("Yearly") == 1
    assert "Paused" not in {e["name"] for e in body["renewals"]}


async def test_insights_flag_a_jump_above_the_3_month_average(api, account):
    user, _ = account
    food = await _cat("Food")
    for months_ago in (1, 2, 3):
        await _spend(user, 100.0, food, NOW - relativedelta(months=months_ago))
    await _spend(user, 300.0, food)

    insights = (await api.get("/v1/analytics/insights")).json()
    assert insights[0]["category"] == "Food" and insights[0]["pct_change"] == 200.0
