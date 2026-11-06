"""The QStash jobs, run against mongomock so stored dates come back naive as in production.

Before these tests existed all three original jobs crashed on every run, comparing
those naive dates with timezone-aware ones.
"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

from app.background import jobs
from app.models import (
    Contact, DeviceToken, Expense, ExpenseCategory, IncomeEntry, IncomeSource, LedgerDirection,
    LedgerEntry, Notification, PaymentMethod, RecurrenceCycle, Subscription, SubscriptionCycle,
    SubscriptionStatus, WalletTransaction,
)
from app.models.device_token import Platform
from app.models.expense import Recurrence
from app.models.notification import NotificationDeliveryStatus

NOW = datetime.now(timezone.utc)


async def _other_category():
    return await ExpenseCategory.find_one(ExpenseCategory.name == "Other")


async def _recurring_expense(user, wallet, next_date, amount=100.0):
    category = await _other_category()
    expense = Expense(
        user_id=user.id, wallet_id=wallet.id, title="Netflix", amount=amount,
        category_id=category.id, date=NOW, payment_method=PaymentMethod.UPI, is_recurring=True,
        recurrence=Recurrence(cycle=RecurrenceCycle.MONTHLY, next_date=next_date),
    )
    await expense.insert()
    return expense


async def _subscription(user, days_until_billing, **overrides):
    sub = Subscription(
        user_id=user.id, name="Gym", amount=500.0, cycle=SubscriptionCycle.MONTHLY,
        start_date=NOW, next_billing_date=NOW + timedelta(days=days_until_billing), **overrides,
    )
    await sub.insert()
    return sub


async def _types(user):
    return sorted(n.type for n in await Notification.find({"user_id": str(user.id)}).to_list())


async def test_recurring_expense_is_created_once_and_debits_the_wallet(account, pushes):
    user, wallet = account
    parent = await _recurring_expense(user, wallet, NOW - timedelta(hours=1))

    assert await jobs.process_recurring_expenses() == {"created": 1, "due": 1}
    assert await jobs.process_recurring_expenses() == {"created": 0, "due": 0}  # retry is safe

    children = await Expense.find({"is_recurring": False, "user_id": user.id}).to_list()
    assert len(children) == 1 and children[0].wallet_id == wallet.id
    assert await WalletTransaction.find({"reference_id": children[0].id}).count() == 1
    assert (await Expense.get(parent.id)).recurrence.next_date > NOW.replace(tzinfo=None)


async def test_paused_recurring_expense_is_not_created(account, pushes):
    user, wallet = account
    parent = await _recurring_expense(user, wallet, NOW - timedelta(hours=1))
    parent.recurrence.is_active = False
    await parent.save()
    assert await jobs.process_recurring_expenses() == {"created": 0, "due": 0}


async def test_recurring_income_credits_wallet_on_its_day(account, pushes):
    user, wallet = account
    await IncomeEntry(
        user_id=user.id, title="Salary", amount=50000.0, source=IncomeSource.SALARY, date=NOW,
        is_recurring=True, recurrence_day=1, next_date=NOW - timedelta(hours=1),
    ).insert()

    assert (await jobs.process_recurring_income())["created"] == 1
    assert (await jobs.process_recurring_income())["created"] == 0

    txns = await WalletTransaction.find({"wallet_id": wallet.id}).to_list()
    assert [t.amount for t in txns] == [50000.0]
    assert await _types(user) == ["income_added"]


async def test_subscription_billed_once_and_date_moves_on(account, pushes):
    user, wallet = account
    sub = await _subscription(user, 0)

    assert (await jobs.process_subscriptions())["billed"] == 1
    assert (await jobs.process_subscriptions())["billed"] == 0

    assert await WalletTransaction.find({"wallet_id": wallet.id}).count() == 1
    assert (await Subscription.get(sub.id)).next_billing_date > NOW.replace(tzinfo=None)
    assert await _types(user) == ["subscription_renewed"]


async def test_subscription_reminder_uses_its_days_and_is_not_repeated(account, pushes):
    user, _ = account
    await _subscription(user, 7, reminder_days=[7, 3, 1])
    await _subscription(user, 5, reminder_days=[7, 3, 1])

    await jobs.process_subscriptions()
    await jobs.process_subscriptions()

    assert await _types(user) == ["subscription_reminder"]


async def test_trial_warns_then_converts_and_bills_on_its_end_date(account, pushes):
    user, wallet = account
    ends_in_3 = await _subscription(
        user, 3, is_trial=True, trial_end_date=NOW + timedelta(days=3), status=SubscriptionStatus.TRIAL,
        reminder_days=[],
    )
    await jobs.process_subscriptions()
    assert await _types(user) == ["subscription_trial_ending"]
    assert await WalletTransaction.find({"wallet_id": wallet.id}).count() == 0

    ends_in_3.next_billing_date = NOW
    ends_in_3.trial_end_date = NOW
    await ends_in_3.save()
    await jobs.process_subscriptions()

    stored = await Subscription.get(ends_in_3.id)
    assert stored.status == SubscriptionStatus.ACTIVE and stored.is_trial is False
    assert await WalletTransaction.find({"wallet_id": wallet.id}).count() == 1


async def test_subscription_without_auto_deduct_moves_on_without_charging(account, pushes):
    user, wallet = account
    sub = await _subscription(user, -1, auto_deduct=False)
    await jobs.process_subscriptions()
    assert await WalletTransaction.find({"wallet_id": wallet.id}).count() == 0
    assert (await Subscription.get(sub.id)).next_billing_date > NOW.replace(tzinfo=None)


async def test_paused_subscription_is_left_alone(account, pushes):
    user, wallet = account
    await _subscription(user, 0, status=SubscriptionStatus.PAUSED)
    assert (await jobs.process_subscriptions())["total"] == 0


async def test_due_reminders_cover_recurring_and_loans(account, pushes):
    user, wallet = account
    await _recurring_expense(user, wallet, NOW + timedelta(days=1))
    contact = Contact(user_id=user.id, name="Rohan", phone="+919876543210")
    await contact.insert()
    await LedgerEntry(
        user_id=user.id, contact_id=contact.id, direction=LedgerDirection.LENT, amount=500.0,
        remaining_amount=500.0, date=NOW, due_date=NOW + timedelta(days=1),
    ).insert()

    await jobs.process_due_reminders()
    await jobs.process_due_reminders()

    assert await _types(user) == ["loan_due", "recurring_due"]
    loan = await Notification.find_one({"type": "loan_due"})
    assert "Rohan owes you ₹500.00, due tomorrow" in loan.body


async def test_settled_loan_gets_no_reminder(account, pushes):
    user, _ = account
    contact = Contact(user_id=user.id, name="Rohan", phone="+919876543210")
    await contact.insert()
    await LedgerEntry(
        user_id=user.id, contact_id=contact.id, direction=LedgerDirection.LENT, amount=500.0,
        remaining_amount=0.0, status="settled", date=NOW, due_date=NOW + timedelta(days=1),
    ).insert()
    assert await jobs.process_due_reminders() == {"sent": 0}


async def test_daily_summary_only_for_opted_in_users_with_spending(account, pushes):
    user, wallet = account
    category = await _other_category()
    assert await jobs.send_daily_summaries() == {"sent": 0}  # off by default

    user.notification_preferences.daily_summary = True
    await user.save()
    assert await jobs.send_daily_summaries() == {"sent": 0}  # on, but nothing spent

    from app.services.notification_service import NotificationService

    local = NotificationService._user_now(user.notification_preferences)
    await Expense(
        user_id=user.id, title="Lunch", amount=250.0, category_id=category.id,
        date=datetime(local.year, local.month, local.day, 12), payment_method=PaymentMethod.UPI,
    ).insert()
    assert await jobs.send_daily_summaries() == {"sent": 1}
    assert "You spent ₹250.00 today" in (await Notification.find_one({"type": "daily_summary"})).body


async def test_purge_removes_only_expenses_deleted_over_30_days_ago(account, monkeypatch):
    from app.services.cloudinary_service import CloudinaryService

    user, _ = account
    category = await _other_category()
    removed_bills = []

    async def fake_delete(cls, user_id, expense_id):
        removed_bills.append(expense_id)

    monkeypatch.setattr(CloudinaryService, "delete_expense_bill", classmethod(fake_delete))

    def expense(age_days):
        return Expense(
            user_id=user.id, title="x", amount=1.0, category_id=category.id, date=NOW,
            payment_method=PaymentMethod.CASH, is_deleted=True, bill_url="https://img",
            deleted_at=NOW - timedelta(days=age_days),
        )

    old, recent = expense(31), expense(29)
    await old.insert()
    await recent.insert()

    assert await jobs.purge_deleted_expenses() == {"purged": 1}
    assert await Expense.get(old.id) is None and await Expense.get(recent.id) is not None
    assert removed_bills == [str(old.id)]


async def test_pending_notification_is_delivered_with_its_type_for_deep_links(account, pushes):
    user, _ = account
    await DeviceToken(user_id=str(user.id), fcm_token="tok", platform=Platform.ANDROID).insert()
    held = Notification(
        user_id=str(user.id), type="subscription_reminder", title="t", body="b",
        payload={"subscription_id": "abc"}, delivery_status=NotificationDeliveryStatus.PENDING,
        scheduled_for=NOW - timedelta(minutes=1),
    )
    future = Notification(
        user_id=str(user.id), type="x", title="t", body="b",
        delivery_status=NotificationDeliveryStatus.PENDING, scheduled_for=NOW + timedelta(hours=1),
    )
    await held.insert()
    await future.insert()

    assert await jobs.process_pending_notifications() == {"processed": 1}

    assert pushes[0]["data"] == {"type": "subscription_reminder", "subscription_id": "abc"}
    assert (await Notification.get(held.id)).delivery_status == NotificationDeliveryStatus.SENT
    assert (await Notification.get(future.id)).delivery_status == NotificationDeliveryStatus.PENDING


async def test_low_balance_alert_fires_once_a_day_at_the_users_limit(account, pushes):
    from app.services.alert_service import check_low_balance

    user, wallet = account
    user.low_balance_threshold = 20000.0
    await check_low_balance(user, wallet.id)
    await check_low_balance(user, wallet.id)
    assert await _types(user) == ["low_balance"]

    user.low_balance_threshold = 500.0  # balance is 10000, above this limit
    await Notification.find({"user_id": str(user.id)}).delete()
    await check_low_balance(user, wallet.id)
    assert await _types(user) == []


async def test_budget_warns_at_80_and_100_percent_once_each(account, pushes):
    from app.services.alert_service import check_budget

    user, _ = account
    category = await _other_category()
    user.category_budgets[str(category.id)] = 1000.0

    async def spend(amount):
        await Expense(
            user_id=user.id, title="x", amount=amount, category_id=category.id, date=NOW,
            payment_method=PaymentMethod.CASH,
        ).insert()
        await check_budget(user, category.id)

    await spend(700.0)
    assert await _types(user) == []
    await spend(150.0)
    await spend(10.0)
    assert await _types(user) == ["budget_warning"]
    await spend(200.0)
    await spend(10.0)
    assert await _types(user) == ["budget_exceeded", "budget_warning"]
