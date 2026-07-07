from datetime import datetime, timezone

from app.models.expense import RecurrenceCycle
from app.models.subscription import SubscriptionCycle
from app.models.user import NotificationPreferences
from app.routers.analytics import _trend_summary_metrics
from app.services.notification_service import NotificationService
from app.services.scheduler_service import _advance_cycle, _advance_subscription_cycle


def test_trend_summary_uses_current_month_not_previous_month():
    now = datetime(2026, 7, 5, tzinfo=timezone.utc)
    current_month_start = datetime(2026, 7, 1, tzinfo=timezone.utc)
    results = [
        {"expenses": 100.0},
        {"expenses": 200.0},
        {"expenses": 300.0},
        {"expenses": 400.0},
        {"expenses": 500.0},
        {"expenses": 1000.0},
    ]

    average_daily_spend, overall_change_pct = _trend_summary_metrics(
        results, now, current_month_start
    )

    assert average_daily_spend == 200.0
    assert overall_change_pct == 100.0


def test_subscription_cycle_custom_days_advances_from_current_date():
    current = datetime(2026, 7, 5, tzinfo=timezone.utc)

    assert _advance_subscription_cycle(
        current, SubscriptionCycle.CUSTOM, 10
    ) == datetime(2026, 7, 15, tzinfo=timezone.utc)


def test_recurring_expense_monthly_cycle_handles_month_end():
    current = datetime(2026, 1, 31, tzinfo=timezone.utc)

    assert _advance_cycle(current, RecurrenceCycle.MONTHLY) == datetime(
        2026, 2, 28, tzinfo=timezone.utc
    )


def test_quiet_hours_overnight_window(monkeypatch):
    prefs = NotificationPreferences(
        quiet_hours_enabled=True,
        quiet_hours_start="22:00",
        quiet_hours_end="08:00",
        timezone="UTC",
    )
    monkeypatch.setattr(
        NotificationService,
        "_user_now",
        staticmethod(lambda _prefs: datetime(2026, 7, 5, 23, 30, tzinfo=timezone.utc)),
    )

    assert NotificationService._is_quiet_hours(prefs) is True


def test_quiet_hours_malformed_times_do_not_block_notifications():
    prefs = NotificationPreferences(
        quiet_hours_enabled=True,
        quiet_hours_start="bad",
        quiet_hours_end="08:00",
        timezone="UTC",
    )

    assert NotificationService._is_quiet_hours(prefs) is False
