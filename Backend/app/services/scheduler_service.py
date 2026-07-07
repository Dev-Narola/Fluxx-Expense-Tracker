"""
Scheduler service for Flux Finance.

Responsibilities:
  * Process recurring expenses (duplicate when due, debit wallet).
  * Process subscription auto-deduct billing & reminders.
  * Process notifications deferred by quiet hours.

Production considerations:
  * APScheduler starts inside the web process today. If Render horizontally scales
    the web service to >1 dyno, jobs run N times per day. To stay safe with
    single-dyno deploys we add a file lock; for multi-dyno / HA deploys
    ``process_recurring_expenses`` / ``process_subscriptions`` / etc. should
    instead be triggered by an external cron (Render Cron Job) hitting a
    protected internal endpoint, or by Celery Beat. See ``is_scheduler_leader``
    for the guard.
"""
from __future__ import annotations

import logging
import os
import tempfile
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from typing import Iterator

from apscheduler.schedulers.asyncio import AsyncIOScheduler
from dateutil.relativedelta import relativedelta

logger = logging.getLogger(__name__)


# ── Distributed-lock guard ─────────────────────────────────────────────
# When running with multiple web dynos, we use a local lockfile so only one
# dyno on a single host runs the scheduler. The remaining dynos skip
# ``scheduler.start()`` entirely.
_LEADER_LOCK_PATH = os.path.join(
    tempfile.gettempdir(), "flux_scheduler_leader.lock"
)
_LEADER_LOCK_FD: int | None = None


@contextmanager
def _scheduler_leader_lock() -> Iterator[bool]:
    """
    Returns True exactly once per host. Subsequent processes on the same host
    (multi-dyno) will get False and skip starting the scheduler.

    This is a lightweight single-host guard. For cross-host scheduling use
    an external cron / Celery Beat with a Mongo-backed lock instead.
    """
    if os.name == "nt":  # Windows — single-dyno friendly, multi-worker via Beat instead.
        yield True
        return

    import fcntl  # POSIX only; on Windows fcntl is missing.

    global _LEADER_LOCK_FD
    if _LEADER_LOCK_FD is not None:
        yield True
        return

    fd = os.open(_LEADER_LOCK_PATH, os.O_CREAT | os.O_RDWR)
    try:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            _LEADER_LOCK_FD = fd
            yield True
        except BlockingIOError:
            yield False
    finally:
        if _LEADER_LOCK_FD != fd:
            try:
                os.close(fd)
            except OSError:
                pass


# ── Public service class ───────────────────────────────────────────────


class SchedulerService:
    scheduler = AsyncIOScheduler()

    @classmethod
    def start(cls) -> None:
        """Starts the background scheduler (only on leader dyno)."""
        if cls.scheduler.running:
            return

        with _scheduler_leader_lock() as is_leader:
            if not is_leader:
                logger.warning(
                    "Scheduler NOT started — another dyno on this host holds the leader lock."
                )
                return

            cls.scheduler.add_job(
                cls.process_recurring_expenses,
                "cron",
                hour=0,
                minute=0,
                id="recurring_expenses_job",
                replace_existing=True,
                max_instances=1,
                coalesce=True,
            )
            cls.scheduler.add_job(
                cls.process_subscriptions,
                "cron",
                hour=9,
                minute=0,
                id="subscriptions_job",
                replace_existing=True,
                max_instances=1,
                coalesce=True,
            )
            cls.scheduler.add_job(
                cls.process_pending_notifications,
                "interval",
                minutes=15,
                id="pending_notifications_job",
                replace_existing=True,
                max_instances=1,
                coalesce=True,
            )
            cls.scheduler.start()
            logger.info(
                "Scheduler started "
                "(recurring expenses @ 00:00, subscriptions @ 09:00, "
                "pending notifications every 15m)."
            )

    @classmethod
    def stop(cls) -> None:
        """Stops the scheduler."""
        global _LEADER_LOCK_FD
        if cls.scheduler.running:
            cls.scheduler.shutdown(wait=False)
            logger.info("Scheduler stopped.")
        if _LEADER_LOCK_FD is not None:
            try:
                os.close(_LEADER_LOCK_FD)
            except OSError:
                pass
            _LEADER_LOCK_FD = None

    # ── Recurring Expenses ──────────────────────────────────────────────

    @staticmethod
    async def process_recurring_expenses() -> None:
        """
        Daily job (00:00 UTC) that:
          1. Finds expenses with ``is_recurring=True``, ``is_deleted=False``
             and ``recurrence.is_active=True`` whose ``recurrence.next_date`` is
             today or earlier.
          2. Duplicates each as a new expense on the wallet.
          3. Advances ``recurrence.next_date`` by one cycle.
          4. Skips silently when the parent expense no longer exists.
        """
        from app.models.expense import Expense, RecurrenceCycle
        from app.services.wallet_service import WalletService
        from app.models.wallet_transaction import (
            WalletTransactionSource,
            WalletTransactionType,
        )

        now = datetime.now(timezone.utc)
        today = now.replace(hour=0, minute=0, second=0, microsecond=0)
        logger.info("Processing recurring expenses at %s", now.isoformat())

        recurring = await Expense.find(
            Expense.is_recurring == True,  # noqa: E712 — Beanie comparator
            Expense.is_deleted == False,  # noqa: E712
        ).to_list()

        created = 0
        skipped = 0
        for parent in recurring:
            if parent.recurrence is None or not parent.recurrence.is_active:
                skipped += 1
                continue
            if parent.recurrence.next_date > today:
                continue

            # Clone the expense with today's date.
            new_expense = Expense(
                user_id=parent.user_id,
                wallet_id=parent.wallet_id,
                title=parent.title,
                amount=parent.amount,
                category_id=parent.category_id,
                date=now,
                payment_method=parent.payment_method,
                note=parent.note,
                bill_url=parent.bill_url,
                bill_thumbnail_url=parent.bill_thumbnail_url,
                is_recurring=False,  # child is not itself recurring
            )
            await new_expense.insert()
            await WalletService.create_transaction(
                user_id=str(parent.user_id),
                wallet_id=str(parent.wallet_id),
                amount=parent.amount,
                txn_type=WalletTransactionType.DEBIT,
                source=WalletTransactionSource.EXPENSE,
                reference_id=str(new_expense.id),
                description=f"Recurring: {parent.title}",
            )

            # Advance next_date on the parent.
            parent.recurrence.next_date = _advance_cycle(
                parent.recurrence.next_date, parent.recurrence.cycle
            )
            parent.updated_at = now
            await parent.save()
            created += 1

        logger.info(
            "Recurring expenses: created=%d skipped=%d total_seen=%d",
            created,
            skipped,
            len(recurring),
        )

    # ── Pending Notifications ───────────────────────────────────────────

    @staticmethod
    async def process_pending_notifications() -> None:
        from app.services.notification_service import NotificationService

        try:
            await NotificationService.process_pending_notifications()
        except Exception as exc:  # pragma: no cover — top-level safety
            logger.error("Error processing pending notifications: %s", exc)

    # ── Subscription Billing & Reminders ───────────────────────────────

    @staticmethod
    async def process_subscriptions() -> None:
        """
        Daily job (09:00 UTC) that:
          1. For each ACTIVE subscription with ``next_billing_date <= today``
             and ``auto_deduct=True``: creates an Expense + WalletTransaction
             debit, advances ``next_billing_date``, fires a renewal push.
          2. For each ACTIVE subscription whose billing is in
             ``reminder_days`` ahead: fires a reminder push.
          3. For each subscription on trial whose ``trial_end_date`` is in
             ``{3,1,0}`` days: fires a trial-ending push.
        """
        from app.models.expense import Expense, PaymentMethod
        from app.models.expense_category import ExpenseCategory
        from app.models.subscription import (
            Subscription,
            SubscriptionStatus,
        )
        from app.models.user import User
        from app.models.wallet import Wallet
        from app.models.wallet_transaction import (
            WalletTransactionSource,
            WalletTransactionType,
        )
        from app.services.notification_service import NotificationService
        from app.services.wallet_service import WalletService

        today = datetime.now(timezone.utc).replace(
            hour=0, minute=0, second=0, microsecond=0
        )
        logger.info("Processing subscriptions at %s", today.isoformat())

        active_subs = await Subscription.find(
            {"status": {"$in": [SubscriptionStatus.ACTIVE, SubscriptionStatus.TRIAL]}}
        ).to_list()

        billed = 0
        reminded = 0
        trial_warned = 0

        for sub in active_subs:
            user = await User.get(sub.user_id)
            if not user:
                continue

            sub_today = sub.next_billing_date.replace(
                hour=0, minute=0, second=0, microsecond=0
            )
            days_until_billing = (sub_today - today).days

            # 1. Auto-deduct on billing day
            if days_until_billing <= 0 and sub.auto_deduct:
                if sub.is_trial and sub.trial_end_date and sub.trial_end_date > today:
                    logger.info(
                        "Skipping billing for subscription %s; trial ends at %s",
                        sub.id,
                        sub.trial_end_date.isoformat(),
                    )
                    continue

                wallet = await Wallet.find_one(
                    Wallet.user_id == sub.user_id, Wallet.is_default == True
                )
                if not wallet:
                    logger.error(
                        "Auto-deduct skipped for subscription %s: no default wallet",
                        sub.id,
                    )
                    continue

                category_id = sub.category_id
                if category_id is None:
                    category = await ExpenseCategory.find_one(
                        ExpenseCategory.name == "Bills",
                        ExpenseCategory.is_default == True,
                    )
                    category_id = category.id if category else None

                if category_id is None:
                    logger.error(
                        "Auto-deduct skipped for subscription %s: no category available",
                        sub.id,
                    )
                    continue

                expense = Expense(
                    user_id=sub.user_id,
                    wallet_id=wallet.id,
                    title=sub.name,
                    amount=sub.amount,
                    category_id=category_id,
                    date=datetime.now(timezone.utc),
                    payment_method=PaymentMethod.CARD,
                    note=f"Auto-deduct: {sub.name}",
                    is_recurring=False,
                )
                try:
                    await expense.insert()
                    await WalletService.create_transaction(
                        user_id=str(sub.user_id),
                        wallet_id=str(wallet.id),
                        amount=sub.amount,
                        txn_type=WalletTransactionType.DEBIT,
                        source=WalletTransactionSource.SUBSCRIPTION,
                        reference_id=str(expense.id),
                        description=f"Subscription: {sub.name}",
                    )
                except Exception as exc:
                    logger.exception(
                        "Auto-deduct failed for subscription %s: %s",
                        sub.id,
                        exc,
                    )
                    if expense.id is not None:
                        try:
                            await expense.delete()
                        except Exception:
                            logger.exception(
                                "Could not roll back failed subscription expense %s",
                                expense.id,
                            )
                    continue

                sub.next_billing_date = _advance_subscription_cycle(
                    sub.next_billing_date, sub.cycle, sub.cycle_days
                )
                await sub.save()
                billed += 1

                if user.notification_preferences.sub_renewed:
                    try:
                        await NotificationService.dispatch(
                            user=user,
                            type="subscription_renewed",
                            title="Subscription Charged",
                            body=f"₹{sub.amount} deducted for {sub.name}.",
                            payload={"subscription_id": str(sub.id)},
                            is_critical=False,
                        )
                    except Exception as exc:
                        logger.exception(
                            "Renewal notification failed for sub %s: %s",
                            sub.id,
                            exc,
                        )

            # 2. Upcoming billing reminders
            elif days_until_billing in (sub.reminder_days or []):
                should_send = False
                prefs = user.notification_preferences
                if days_until_billing == 7 and prefs.sub_7_days:
                    should_send = True
                elif days_until_billing == 3 and prefs.sub_3_days:
                    should_send = True
                elif days_until_billing == 1 and prefs.sub_1_day:
                    should_send = True
                elif days_until_billing not in (1, 3, 7):
                    should_send = True  # custom-day fallback

                if should_send:
                    try:
                        await NotificationService.dispatch(
                            user=user,
                            type="subscription_reminder",
                            title="Upcoming Subscription",
                            body=(
                                f"{sub.name} (₹{sub.amount}) is due in "
                                f"{days_until_billing} day(s)."
                            ),
                            payload={"subscription_id": str(sub.id)},
                            is_critical=False,
                        )
                        reminded += 1
                    except Exception as exc:
                        logger.exception(
                            "Reminder notification failed for sub %s: %s",
                            sub.id,
                            exc,
                        )

            # 3. Trial ending alert  (FIX: was `has_trial`, model uses `is_trial`)
            if sub.is_trial and sub.trial_end_date:
                trial_today = sub.trial_end_date.replace(
                    hour=0, minute=0, second=0, microsecond=0
                )
                days_to_trial_end = (trial_today - today).days
                if (
                    days_to_trial_end in (3, 1, 0)
                    and user.notification_preferences.sub_trial_ending
                ):
                    try:
                        await NotificationService.dispatch(
                            user=user,
                            type="subscription_trial_ending",
                            title="Trial Ending Soon",
                            body=(
                                f"Your trial for {sub.name} ends in "
                                f"{days_to_trial_end} day(s)."
                            ),
                            payload={"subscription_id": str(sub.id)},
                            is_critical=False,
                        )
                        trial_warned += 1
                    except Exception as exc:
                        logger.exception(
                            "Trial notification failed for sub %s: %s",
                            sub.id,
                            exc,
                        )

        logger.info(
            "Subscriptions processed: billed=%d reminded=%d trial_warned=%d total=%d",
            billed,
            reminded,
            trial_warned,
            len(active_subs),
        )


# ── Helpers ────────────────────────────────────────────────────────────


def _advance_cycle(current: datetime, cycle) -> datetime:
    """Advance a recurring expense's next_date by one cycle."""
    from app.models.expense import RecurrenceCycle

    if cycle == RecurrenceCycle.DAILY:
        return current + timedelta(days=1)
    if cycle == RecurrenceCycle.WEEKLY:
        return current + timedelta(weeks=1)
    if cycle == RecurrenceCycle.MONTHLY:
        return current + relativedelta(months=1)
    if cycle == RecurrenceCycle.YEARLY:
        return current + relativedelta(years=1)
    return current + relativedelta(months=1)


def _advance_subscription_cycle(
    current: datetime, cycle, cycle_days: int | None = None
) -> datetime:
    """Advance a subscription's billing date by one cycle."""
    from app.models.subscription import SubscriptionCycle

    if cycle == SubscriptionCycle.WEEKLY:
        return current + timedelta(weeks=1)
    if cycle == SubscriptionCycle.MONTHLY:
        return current + relativedelta(months=1)
    if cycle == SubscriptionCycle.YEARLY:
        return current + relativedelta(years=1)
    if cycle == SubscriptionCycle.CUSTOM and cycle_days:
        return current + timedelta(days=cycle_days)
    return current + relativedelta(months=1)
