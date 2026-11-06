"""Date helpers shared by routers and background jobs."""
from datetime import datetime, timedelta, timezone
from typing import Optional

from dateutil.relativedelta import relativedelta

from app.models.expense import RecurrenceCycle
from app.models.subscription import SubscriptionCycle


def as_utc(value: datetime) -> datetime:
    """Make a datetime timezone-aware.

    Motor returns naive datetimes (stored values are UTC), so comparing one
    with ``datetime.now(timezone.utc)`` raises TypeError without this.
    """
    return value if value.tzinfo else value.replace(tzinfo=timezone.utc)


def start_of_day(value: datetime) -> datetime:
    return as_utc(value).replace(hour=0, minute=0, second=0, microsecond=0)


def advance_recurrence(current: datetime, cycle: RecurrenceCycle) -> datetime:
    """Next date of a recurring expense. Jan 31 + 1 month clamps to Feb 28/29."""
    if cycle == RecurrenceCycle.DAILY:
        return current + timedelta(days=1)
    if cycle == RecurrenceCycle.WEEKLY:
        return current + timedelta(weeks=1)
    if cycle == RecurrenceCycle.YEARLY:
        return current + relativedelta(years=1)
    return current + relativedelta(months=1)


def advance_billing(
    current: datetime, cycle: SubscriptionCycle, cycle_days: Optional[int] = None
) -> datetime:
    """Next billing date of a subscription."""
    if cycle == SubscriptionCycle.WEEKLY:
        return current + timedelta(weeks=1)
    if cycle == SubscriptionCycle.YEARLY:
        return current + relativedelta(years=1)
    if cycle == SubscriptionCycle.CUSTOM and cycle_days:
        return current + timedelta(days=cycle_days)
    return current + relativedelta(months=1)


def next_day_of_month(after: datetime, day: int) -> datetime:
    """The next date after ``after`` that falls on ``day``. Day 31 clamps to short months."""
    candidate = after + relativedelta(day=day)
    if candidate <= after:
        candidate = after + relativedelta(months=1, day=day)
    return candidate
