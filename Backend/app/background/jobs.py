"""
Periodic jobs, run by QStash through ``/internal/tasks/{name}``.
Schedules live in ``scripts/register_qstash_schedules.py``.

* One bad row is logged and skipped, so it can't stop everyone else's billing.
* Before money moves, a row is claimed with a compare-and-set on its next date,
  so a QStash retry can't charge twice.

shortcut: each job handles every due row in one request, which fits Render's
time limit up to roughly 500 users. Add batching after that.
"""
from __future__ import annotations

import logging
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, Optional, Type

from beanie import Document, PydanticObjectId

from app.core.mongo_utils import safe_aggregate
from app.models import (
    Contact, Expense, ExpenseCategory, IncomeEntry, LedgerDirection, LedgerEntry, LedgerStatus,
    PaymentMethod, Subscription, SubscriptionStatus, User, Wallet, WalletTransactionSource,
    WalletTransactionType,
)
from app.services.alert_service import check_budget, check_low_balance
from app.services.cloudinary_service import CloudinaryService
from app.services.notification_service import NotificationService
from app.services.wallet_service import WalletService
from app.utils.dates import advance_billing, advance_recurrence, next_day_of_month, start_of_day
from app.utils.money import money

logger = logging.getLogger(__name__)

_SOFT_DELETE_RETENTION = timedelta(days=30)
_TRIAL_ALERT_DAYS = (3, 1, 0)


async def _claim(
    model: Type[Document], doc_id: PydanticObjectId, field: str, old: datetime, new: datetime
) -> bool:
    """Move ``field`` from old to new. False means another run already handled this row."""
    result = await model.get_pymongo_collection().update_one(
        {"_id": doc_id, field: old}, {"$set": {field: new}}
    )
    return result.modified_count == 1


def _start_of_tomorrow() -> datetime:
    """Dates keep the time of day they were entered at, so "due" has to mean the whole day.
    Comparing with the current time would push most of them to the next day's run."""
    return start_of_day(datetime.now(timezone.utc)) + timedelta(days=1)


# ── Recurring expenses and income ───────────────────────────────────────


async def process_recurring_expenses(_payload: Optional[Dict[str, Any]] = None) -> Dict[str, int]:
    """Copy each recurring expense that has come due and debit the wallet."""
    due = await Expense.find({
        "is_recurring": True,
        "is_deleted": False,
        "recurrence.is_active": True,
        "recurrence.next_date": {"$lt": _start_of_tomorrow()},
    }).to_list()

    created = 0
    for parent in due:
        try:
            created += await _create_recurring_expense(parent)
        except Exception:
            logger.exception("Recurring expense %s failed", parent.id)
    logger.info("Recurring expenses: created=%d due=%d", created, len(due))
    return {"created": created, "due": len(due)}


async def _create_recurring_expense(parent: Expense) -> int:
    wallet_id = parent.wallet_id
    if wallet_id is None:
        wallet = await WalletService.default_wallet(parent.user_id)
        if wallet is None:
            logger.error("Recurring expense %s skipped: no default wallet", parent.id)
            return 0
        wallet_id = wallet.id

    due_date = parent.recurrence.next_date
    next_date = advance_recurrence(due_date, parent.recurrence.cycle)
    if not await _claim(Expense, parent.id, "recurrence.next_date", due_date, next_date):
        return 0

    child = Expense(
        user_id=parent.user_id,
        wallet_id=wallet_id,
        title=parent.title,
        amount=parent.amount,
        category_id=parent.category_id,
        date=due_date,
        payment_method=parent.payment_method,
        note=parent.note,
    )
    await child.insert()
    await WalletService.create_transaction(
        user_id=str(parent.user_id),
        wallet_id=str(wallet_id),
        amount=parent.amount,
        txn_type=WalletTransactionType.DEBIT,
        source=WalletTransactionSource.EXPENSE,
        reference_id=str(child.id),
        description=f"Recurring: {parent.title}",
        date=due_date,
    )
    user = await User.get(parent.user_id)
    if user:
        await check_low_balance(user, wallet_id)
        await check_budget(user, parent.category_id)
    return 1


async def process_recurring_income(_payload: Optional[Dict[str, Any]] = None) -> Dict[str, int]:
    """Add each recurring income (salary) on its day of the month and credit the wallet."""
    due = await IncomeEntry.find({
        "is_recurring": True,
        "next_date": {"$lt": _start_of_tomorrow()},
    }).to_list()

    created = 0
    for parent in due:
        try:
            wallet = parent.wallet_id and await Wallet.get(parent.wallet_id)
            if not wallet or wallet.user_id != parent.user_id:  # deleted, or saved before wallets
                wallet = await WalletService.default_wallet(parent.user_id)
            if wallet is None:
                logger.error("Recurring income %s skipped: no default wallet", parent.id)
                continue
            due_date = parent.next_date
            next_date = next_day_of_month(due_date, parent.recurrence_day or due_date.day)
            if not await _claim(IncomeEntry, parent.id, "next_date", due_date, next_date):
                continue

            child = IncomeEntry(
                user_id=parent.user_id,
                title=parent.title,
                amount=parent.amount,
                source=parent.source,
                date=due_date,
                note=parent.note,
                wallet_id=wallet.id,
                transaction_type=parent.transaction_type,
            )
            await child.insert()
            await WalletService.create_transaction(
                user_id=str(parent.user_id),
                wallet_id=str(wallet.id),
                amount=parent.amount,
                txn_type=WalletTransactionType.CREDIT,
                source=WalletTransactionSource.INCOME,
                reference_id=str(child.id),
                description=f"Income: {parent.title}",
                date=due_date,
            )
            created += 1

            user = await User.get(parent.user_id)
            if user and user.notification_preferences.income_added:
                await NotificationService.dispatch(
                    user=user,
                    type="income_added",
                    title="Income added",
                    body=f"{money(parent.amount, user.currency)} from {parent.title} was added to your wallet.",
                    payload={"income_id": str(child.id)},
                )
        except Exception:
            logger.exception("Recurring income %s failed", parent.id)
    logger.info("Recurring income: created=%d due=%d", created, len(due))
    return {"created": created, "due": len(due)}


# ── Subscriptions ───────────────────────────────────────────────────────


async def process_subscriptions(_payload: Optional[Dict[str, Any]] = None) -> Dict[str, int]:
    """Daily pass over subscriptions: trial alerts, billing and reminders."""
    today = start_of_day(datetime.now(timezone.utc))
    subs = await Subscription.find(
        {"status": {"$in": [SubscriptionStatus.ACTIVE, SubscriptionStatus.TRIAL]}}
    ).to_list()

    billed = 0
    for sub in subs:
        try:
            user = await User.get(sub.user_id)
            if user:
                billed += await _process_subscription(sub, user, today)
        except Exception:
            logger.exception("Subscription %s failed", sub.id)
    logger.info("Subscriptions: billed=%d total=%d", billed, len(subs))
    return {"billed": billed, "total": len(subs)}


async def _process_subscription(sub: Subscription, user: User, today: datetime) -> int:
    prefs = user.notification_preferences
    payload = {"subscription_id": str(sub.id)}
    date_key = today.strftime("%Y-%m-%d")

    if sub.is_trial and sub.trial_end_date:
        days_left = (start_of_day(sub.trial_end_date) - today).days
        if days_left in _TRIAL_ALERT_DAYS and prefs.sub_trial_ending:
            when = "today" if days_left == 0 else f"in {days_left} day(s)"
            await NotificationService.dispatch(
                user=user,
                type="subscription_trial_ending",
                title="Trial ending soon",
                body=f"Your {sub.name} free trial ends {when}. You will be charged {money(sub.amount, user.currency)}.",
                payload=payload,
                dedupe_key=f"trial:{sub.id}:{date_key}",
            )
        if days_left <= 0:
            sub.is_trial = False
            sub.status = SubscriptionStatus.ACTIVE
            await sub.save()

    days_until_billing = (start_of_day(sub.next_billing_date) - today).days
    if days_until_billing > 0:
        enabled = {7: prefs.sub_7_days, 3: prefs.sub_3_days, 1: prefs.sub_1_day}
        if days_until_billing in (sub.reminder_days or []) and enabled.get(days_until_billing, True):
            await NotificationService.dispatch(
                user=user,
                type="subscription_reminder",
                title="Upcoming subscription",
                body=f"{sub.name} ({money(sub.amount, user.currency)}) is due in {days_until_billing} day(s).",
                payload=payload,
                dedupe_key=f"sub_reminder:{sub.id}:{date_key}",
            )
        return 0

    if sub.is_trial:  # trial still running: its first bill waits for the trial end
        return 0
    return await _bill_subscription(sub, user)


async def _bill_subscription(sub: Subscription, user: User) -> int:
    wallet = None
    if sub.auto_deduct:
        wallet = sub.wallet_id and await Wallet.get(sub.wallet_id)
        if not wallet or wallet.user_id != sub.user_id:  # deleted, or none chosen
            wallet = await WalletService.default_wallet(sub.user_id)
    category_id = sub.category_id
    if sub.auto_deduct:
        if wallet is None:
            logger.error("Subscription %s not billed: no default wallet", sub.id)
            return 0
        if category_id is None:
            category = await ExpenseCategory.find_one(
                ExpenseCategory.name == "Bills", ExpenseCategory.is_default == True  # noqa: E712
            )
            if category is None:
                logger.error("Subscription %s not billed: no Bills category", sub.id)
                return 0
            category_id = category.id

    due_date = sub.next_billing_date
    next_date = advance_billing(due_date, sub.cycle, sub.cycle_days)
    if not await _claim(Subscription, sub.id, "next_billing_date", due_date, next_date):
        return 0
    if not sub.auto_deduct:
        # Nothing to charge, but the date must still move on or it stays stuck in the past.
        return 0

    try:
        expense = Expense(
            user_id=sub.user_id,
            wallet_id=wallet.id,
            title=sub.name,
            amount=sub.amount,
            category_id=category_id,
            date=due_date,
            payment_method=PaymentMethod.CARD,
            note=f"Auto-deduct: {sub.name}",
        )
        await expense.insert()
        await WalletService.create_transaction(
            user_id=str(sub.user_id),
            wallet_id=str(wallet.id),
            amount=sub.amount,
            txn_type=WalletTransactionType.DEBIT,
            source=WalletTransactionSource.SUBSCRIPTION,
            reference_id=str(expense.id),
            description=f"Subscription: {sub.name}",
            date=due_date,
        )
    except Exception:
        # Give the billing date back so tomorrow's run tries again.
        await _claim(Subscription, sub.id, "next_billing_date", next_date, due_date)
        raise

    if user.notification_preferences.sub_renewed:
        await NotificationService.dispatch(
            user=user,
            type="subscription_renewed",
            title="Subscription charged",
            body=f"{money(sub.amount, user.currency)} deducted for {sub.name}.",
            payload={"subscription_id": str(sub.id)},
        )
    await check_low_balance(user, wallet.id)
    await check_budget(user, category_id)
    return 1


# ── Reminders and summaries ─────────────────────────────────────────────


async def process_due_reminders(_payload: Optional[Dict[str, Any]] = None) -> Dict[str, int]:
    """Tell people about recurring expenses due tomorrow and loans due today or tomorrow."""
    today = start_of_day(datetime.now(timezone.utc))
    tomorrow = today + timedelta(days=1)
    day_after = today + timedelta(days=2)
    date_key = today.strftime("%Y-%m-%d")
    sent = 0

    recurring = await Expense.find({
        "is_recurring": True,
        "is_deleted": False,
        "recurrence.is_active": True,
        "recurrence.next_date": {"$gte": tomorrow, "$lt": day_after},
    }).to_list()
    for expense in recurring:
        try:
            user = await User.get(expense.user_id)
            if user and user.notification_preferences.recurring_expense_reminders:
                await NotificationService.dispatch(
                    user=user,
                    type="recurring_due",
                    title="Recurring expense tomorrow",
                    body=f"{expense.title} {money(expense.amount, user.currency)} is due tomorrow and will be added automatically.",
                    payload={"expense_id": str(expense.id)},
                    dedupe_key=f"recurring:{expense.id}:{date_key}",
                )
                sent += 1
        except Exception:
            logger.exception("Recurring reminder failed for expense %s", expense.id)

    loans = await LedgerEntry.find({
        "status": {"$ne": LedgerStatus.SETTLED},
        "due_date": {"$gte": today, "$lt": day_after},
    }).to_list()
    for entry in loans:
        try:
            user = await User.get(entry.user_id)
            contact = await Contact.get(entry.contact_id)
            if not (user and contact and user.notification_preferences.loan_due):
                continue
            when = "today" if start_of_day(entry.due_date) == today else "tomorrow"
            body = (
                f"{contact.name} owes you {money(entry.remaining_amount, user.currency)}, due {when}."
                if entry.direction == LedgerDirection.LENT
                else f"You owe {contact.name} {money(entry.remaining_amount, user.currency)}, due {when}."
            )
            await NotificationService.dispatch(
                user=user,
                type="loan_due",
                title="Loan due",
                body=body,
                payload={"contact_id": str(contact.id), "entry_id": str(entry.id)},
                dedupe_key=f"loan:{entry.id}:{date_key}",
            )
            sent += 1
        except Exception:
            logger.exception("Loan reminder failed for entry %s", entry.id)

    return {"sent": sent}


async def send_daily_summaries(_payload: Optional[Dict[str, Any]] = None) -> Dict[str, int]:
    """The optional 9 PM "You spent ₹X today" push. Days with no spending send nothing."""
    users = await User.find({"notification_preferences.daily_summary": True}).to_list()
    sent = 0
    for user in users:
        try:
            # Expense dates are the phone's local time stored as-is, so "today"
            # has to be the user's calendar day, not the UTC one.
            local_now = NotificationService._user_now(user.notification_preferences)
            start = datetime(local_now.year, local_now.month, local_now.day)
            rows = await safe_aggregate(
                Expense.get_pymongo_collection(),
                [
                    {"$match": {
                        "user_id": user.id,
                        "is_deleted": False,
                        "date": {"$gte": start, "$lt": start + timedelta(days=1)},
                    }},
                    {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
                ],
            )
            spent = float(rows[0]["total"]) if rows else 0.0
            if spent <= 0:
                continue
            await NotificationService.dispatch(
                user=user,
                type="daily_summary",
                title="Today's spending",
                body=f"You spent {money(spent, user.currency)} today.",
                dedupe_key=f"daily:{start.strftime('%Y-%m-%d')}",
            )
            sent += 1
        except Exception:
            logger.exception("Daily summary failed for user %s", user.id)
    return {"sent": sent}


async def process_pending_notifications(_payload: Optional[Dict[str, Any]] = None) -> Dict[str, int]:
    return {"processed": await NotificationService.process_pending_notifications()}


# ── Clean-up ────────────────────────────────────────────────────────────


async def purge_deleted_expenses(_payload: Optional[Dict[str, Any]] = None) -> Dict[str, int]:
    """Permanently remove expenses deleted over 30 days ago, with their bill photos.

    A job instead of a MongoDB TTL index, which could not remove the photos.
    """
    cutoff = datetime.now(timezone.utc) - _SOFT_DELETE_RETENTION
    expired = await Expense.find({"is_deleted": True, "deleted_at": {"$lte": cutoff}}).to_list()
    purged = 0
    for expense in expired:
        try:
            if expense.bill_url:
                await CloudinaryService.delete_expense_bill(str(expense.user_id), str(expense.id))
            await expense.delete()
            purged += 1
        except Exception:
            logger.exception("Could not purge expense %s", expense.id)
    logger.info("Purged %d deleted expenses", purged)
    return {"purged": purged}
