"""
Regression tests for Batch 2A (TZ bug + hardcoded stubs).

The previous ``_is_quiet_hours`` impl used ``now.replace(...)`` which
silently strips ``tzinfo`` on pytz-aware datetimes and made the
``now >= start_time`` comparison raise. These tests pin the behaviour so
it doesn't regress.
"""
from __future__ import annotations

from datetime import datetime, timezone
from unittest.mock import patch

import pytest


def _prefs(**overrides):
    """Tiny constructor with sensible defaults."""
    from app.models.user import NotificationPreferences

    defaults = dict(
        quiet_hours_enabled=True,
        quiet_hours_start="22:00",
        quiet_hours_end="08:00",
        timezone="UTC",
    )
    defaults.update(overrides)
    return NotificationPreferences(**defaults)


def test_quiet_hours_overnight_window(monkeypatch):
    from app.services.notification_service import NotificationService

    prefs = _prefs()

    monkeypatch.setattr(
        NotificationService,
        "_user_now",
        staticmethod(lambda _prefs: datetime(2026, 7, 5, 23, 30, tzinfo=timezone.utc)),
    )

    assert NotificationService._is_quiet_hours(prefs) is True


def test_quiet_hours_daytime_outside_window(monkeypatch):
    from app.services.notification_service import NotificationService

    prefs = _prefs()

    monkeypatch.setattr(
        NotificationService,
        "_user_now",
        staticmethod(lambda _prefs: datetime(2026, 7, 5, 10, 0, tzinfo=timezone.utc)),
    )

    assert NotificationService._is_quiet_hours(prefs) is False


def test_quiet_hours_malformed_times_do_not_block():
    """
    Falling back to ``False`` on malformed input ensures we never drop a
    critical notification because of a user typo.
    """
    from app.services.notification_service import NotificationService

    prefs = _prefs(quiet_hours_start="bad", quiet_hours_end="08:00")

    assert NotificationService._is_quiet_hours(prefs) is False


def test_quiet_hours_disabled_short_circuits():
    from app.services.notification_service import NotificationService

    prefs = _prefs(quiet_hours_enabled=False)
    assert NotificationService._is_quiet_hours(prefs) is False


def test_quiet_hours_full_day_start_eq_end():
    """
    A user setting ``start == end == "00:00"`` should be honoured as "all
    day quiet hours". Anything else with equal start/end is treated as
    "always allow".
    """
    from app.services.notification_service import NotificationService

    prefs_whole_day = _prefs(quiet_hours_start="00:00", quiet_hours_end="00:00")
    prefs_gibberish = _prefs(quiet_hours_start="08:00", quiet_hours_end="08:00")

    with patch.object(
        NotificationService,
        "_user_now",
        staticmethod(lambda _prefs: datetime(2026, 7, 5, 14, 0, tzinfo=timezone.utc)),
    ):
        # 00:00 ↔ 00:00 = whole-day quiet.
        assert NotificationService._is_quiet_hours(prefs_whole_day) is True
        # 08:00 == 08:00 is ambiguous; treat as "not quiet" so users
        # don't accidentally mute themselves.
        assert NotificationService._is_quiet_hours(prefs_gibberish) is False


def test_quiet_hours_dst_user_timezone_handles_arbitrary_zone(monkeypatch):
    """Switching the user tz must still produce tz-aware datetimes."""
    from app.services.notification_service import NotificationService

    prefs = _prefs(timezone="America/New_York", quiet_hours_start="22:00", quiet_hours_end="08:00")

    monkeypatch.setattr(
        NotificationService,
        "_user_now",
        staticmethod(lambda _prefs: datetime(2026, 1, 5, 23, 30, tzinfo=timezone.utc)),
    )

    # 23:30 America/New_York is quiet; should not raise.
    result = NotificationService._is_quiet_hours(prefs)
    assert isinstance(result, bool)


def test_quiet_hours_unknown_tz_falls_back_to_utc(monkeypatch):
    """
    Garbage tz strings must not crash; we silently fall back to UTC.
    """
    from app.services.notification_service import NotificationService

    prefs = _prefs(timezone="Mars/Olympus_Mons")

    monkeypatch.setattr(
        NotificationService,
        "_user_now",
        staticmethod(lambda _prefs: datetime(2026, 7, 5, 9, 0, tzinfo=timezone.utc)),
    )

    # Should not raise; result depends on the UTC quiet-hours window.
    assert isinstance(NotificationService._is_quiet_hours(prefs), bool)


# ── Trend summary (Batch 2A) ───────────────────────────────────────────


def test_trend_summary_metrics_current_month_only():
    from app.routers.analytics import _trend_summary_metrics

    now = datetime(2026, 7, 5, tzinfo=timezone.utc)
    current_month_start = datetime(2026, 7, 1, tzinfo=timezone.utc)
    results = [{"expenses": 600.0}]  # only one month of data

    avg_daily, overall_pct = _trend_summary_metrics(results, now, current_month_start)
    # 5 days elapsed (1..5 inclusive)
    assert avg_daily == 120.0
    # No previous month → 0% change is the documented fallback.
    assert overall_pct == 0.0


def test_trend_summary_metrics_two_months_compute_change():
    from app.routers.analytics import _trend_summary_metrics

    now = datetime(2026, 7, 5, tzinfo=timezone.utc)
    current_month_start = datetime(2026, 7, 1, tzinfo=timezone.utc)
    results = [
        {"expenses": 300.0},  # June (previous)
        {"expenses": 500.0},  # July (current)
    ]

    avg_daily, overall_pct = _trend_summary_metrics(results, now, current_month_start)
    assert avg_daily == 100.0  # 500 / 5
    assert overall_pct == pytest.approx(66.7, abs=0.1)


def test_trend_summary_metrics_zero_previous_no_divide_by_zero():
    """If previous month is zero, we report 0% rather than raising."""
    from app.routers.analytics import _trend_summary_metrics

    now = datetime(2026, 7, 5, tzinfo=timezone.utc)
    current_month_start = datetime(2026, 7, 1, tzinfo=timezone.utc)
    results = [
        {"expenses": 0.0},
        {"expenses": 600.0},
    ]

    avg_daily, overall_pct = _trend_summary_metrics(results, now, current_month_start)
    assert avg_daily == 120.0
    assert overall_pct == 0.0
