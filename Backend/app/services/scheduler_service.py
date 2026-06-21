import logging
from apscheduler.schedulers.asyncio import AsyncIOScheduler
from datetime import datetime, timedelta, timezone
from dateutil.relativedelta import relativedelta

logger = logging.getLogger(__name__)


class SchedulerService:
    scheduler = AsyncIOScheduler()

    @classmethod
    def start(cls):
        """Starts the background scheduler."""
        if not cls.scheduler.running:
            # Recurring expenses — daily at midnight
            cls.scheduler.add_job(
                cls.process_recurring_expenses,
                'cron', hour=0, minute=0,
                id="recurring_expenses_job"
            )
            # Subscription billing & reminders — daily at 9 AM
            cls.scheduler.add_job(
                cls.process_subscriptions,
                'cron', hour=9, minute=0,
                id="subscriptions_job"
            )
            # Process pending notifications deferred by quiet hours — every 15 minutes
            cls.scheduler.add_job(
                cls.process_pending_notifications,
                'interval', minutes=15,
                id="pending_notifications_job"
            )
            cls.scheduler.start()
            logger.info("Scheduler started (recurring expenses @ 00:00, subscriptions @ 09:00).")

    @classmethod
    def stop(cls):
        """Stops the scheduler."""
        if cls.scheduler.running:
            cls.scheduler.shutdown()
            logger.info("Scheduler stopped.")

    # ── Recurring Expenses ───────────────────────────────────────────

    @staticmethod
    async def process_recurring_expenses():
        logger.info(f"Processing recurring expenses at {datetime.now(timezone.utc)}")
        # 1. Fetch is_recurring == True, is_deleted == False
        # 2. If interval is due → duplicate Expense, debit Wallet
        pass

    # ── Pending Notifications ────────────────────────────────────────

    @staticmethod
    async def process_pending_notifications():
        from app.services.notification_service import NotificationService
        try:
            await NotificationService.process_pending_notifications()
        except Exception as e:
            logger.error(f"Error processing pending notifications: {e}")

    # ── Subscription Billing & Reminders ─────────────────────────────

    @staticmethod
    async def process_subscriptions():
        """
        Daily job (09:00 AM) that:
        1. Checks active subscriptions whose next_billing_date == today.
           → If auto_deduct is True, creates an Expense + WalletTransaction debit,
             then advances next_billing_date by one cycle.
        2. Checks for upcoming reminders based on each sub's reminder_days.
           → Fires an FCM notification stub.
        3. Checks for trial_end_date approaching or past.
           → Fires a trial-ending FCM alert.
        """
        from app.models.subscription import Subscription, SubscriptionStatus, SubscriptionCycle
        from app.models.user import User
        from app.services.notification_service import NotificationService

        today = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)
        logger.info(f"Processing subscriptions at {today}")

        active_subs = await Subscription.find(
            Subscription.status == SubscriptionStatus.ACTIVE
        ).to_list()

        for sub in active_subs:
            user_id = str(sub.user_id)
            user = await User.get(sub.user_id)
            if not user:
                continue
                
            days_until_billing = (sub.next_billing_date.replace(
                hour=0, minute=0, second=0, microsecond=0
            ) - today).days

            # ── Auto-deduct on billing day ───────────────────────────
            if days_until_billing <= 0 and sub.auto_deduct:
                logger.info(f"Auto-deducting subscription '{sub.name}' for user {user_id}")
                # In production: create Expense + WalletTransaction via services
                # Advance billing date
                sub.next_billing_date = _advance_date(sub.next_billing_date, sub.cycle, sub.cycle_days)
                await sub.save()
                
                if user.notification_preferences.sub_renewed:
                    await NotificationService.dispatch(
                        user=user,
                        type="subscription_renewed",
                        title="Subscription Charged",
                        body=f"₹{sub.amount} deducted for {sub.name}.",
                        payload={"subscription_id": str(sub.id)},
                        is_critical=False
                    )

            # ── Upcoming billing reminders ───────────────────────────
            elif days_until_billing in (sub.reminder_days or []):
                # Check specific preference based on days
                should_send = False
                if days_until_billing == 7 and user.notification_preferences.sub_7_days:
                    should_send = True
                elif days_until_billing == 3 and user.notification_preferences.sub_3_days:
                    should_send = True
                elif days_until_billing == 1 and user.notification_preferences.sub_1_day:
                    should_send = True
                elif days_until_billing not in [1, 3, 7]:
                    should_send = True # Fallback for custom days
                    
                if should_send:
                    await NotificationService.dispatch(
                        user=user,
                        type="subscription_reminder",
                        title="Upcoming Subscription",
                        body=f"{sub.name} (₹{sub.amount}) is due in {days_until_billing} day(s).",
                        payload={"subscription_id": str(sub.id)},
                        is_critical=False
                    )

            # ── Trial ending alert ───────────────────────────────────
            if sub.has_trial and sub.trial_end_date:
                days_to_trial_end = (sub.trial_end_date.replace(
                    hour=0, minute=0, second=0, microsecond=0
                ) - today).days
                if days_to_trial_end in [3, 1, 0] and user.notification_preferences.sub_trial_ending:
                    await NotificationService.dispatch(
                        user=user,
                        type="subscription_trial_ending",
                        title="Trial Ending Soon",
                        body=f"Your trial for {sub.name} ends in {days_to_trial_end} day(s).",
                        payload={"subscription_id": str(sub.id)},
                        is_critical=False
                    )

        logger.info(f"Subscription processing complete. Evaluated {len(active_subs)} subscriptions.")


def _advance_date(current: datetime, cycle, cycle_days: int | None = None) -> datetime:
    from app.models.subscription import SubscriptionCycle
    if cycle == SubscriptionCycle.WEEKLY:
        return current + timedelta(weeks=1)
    elif cycle == SubscriptionCycle.MONTHLY:
        return current + relativedelta(months=1)
    elif cycle == SubscriptionCycle.YEARLY:
        return current + relativedelta(years=1)
    elif cycle == SubscriptionCycle.CUSTOM and cycle_days:
        return current + timedelta(days=cycle_days)
    return current + relativedelta(months=1)
