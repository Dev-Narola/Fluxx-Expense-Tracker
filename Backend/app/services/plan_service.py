"""Flux Pro and the free plan's monthly allowances.

Every feature is free. The two that cost money to run (SMS sent by Flux, and reading bill
photos) come with a monthly allowance; Pro removes it. Allowances are set in the server's
environment, so they can change without a new app.
"""
from __future__ import annotations

from datetime import datetime, timezone
from typing import Any, Dict, Literal

from app.core.config import settings
from app.models.user import User
from app.utils.dates import as_utc

Kind = Literal["sms", "scan"]
_FIELDS: Dict[str, str] = {"sms": "sms_sent_this_month", "scan": "scans_this_month"}


def _month(now: datetime | None = None) -> str:
    return (now or datetime.now(timezone.utc)).strftime("%Y-%m")


def is_pro(user: User) -> bool:
    return bool(user.pro_until and as_utc(user.pro_until) > datetime.now(timezone.utc))


def limit_for(kind: Kind) -> int:
    return settings.FREE_SMS_PER_MONTH if kind == "sms" else settings.FREE_SCANS_PER_MONTH


def used(user: User, kind: Kind) -> int:
    return getattr(user, _FIELDS[kind]) if user.usage_month == _month() else 0


async def _start_month_if_new(user: User) -> None:
    month = _month()
    if user.usage_month != month:
        await User.get_pymongo_collection().update_one(
            {"_id": user.id, "usage_month": {"$ne": month}},
            {"$set": {"usage_month": month, "sms_sent_this_month": 0, "scans_this_month": 0}},
        )
        user.usage_month, user.sms_sent_this_month, user.scans_this_month = month, 0, 0


async def use_allowance(user: User, kind: Kind) -> bool:
    """Counts one use. False when a free user has none left this month (nothing counted).
    The check and the count are one database step, so two requests can't both take the last one."""
    await _start_month_if_new(user)
    field = _FIELDS[kind]
    query: Dict[str, Any] = {"_id": user.id, "usage_month": _month()}
    if not is_pro(user):
        query[field] = {"$lt": limit_for(kind)}
    result = await User.get_pymongo_collection().update_one(query, {"$inc": {field: 1}})
    if result.modified_count:
        setattr(user, field, getattr(user, field) + 1)
        return True
    return False


async def give_back(user_id: Any, kind: Kind) -> None:
    """Undo a use that came to nothing (the SMS wasn't delivered, the scan failed)."""
    field = _FIELDS[kind]
    await User.get_pymongo_collection().update_one(
        {"_id": user_id, "usage_month": _month(), field: {"$gt": 0}}, {"$inc": {field: -1}}
    )


def summary(user: User) -> Dict[str, Any]:
    pro = is_pro(user)
    return {
        "is_pro": pro,
        "pro_until": as_utc(user.pro_until).isoformat() if user.pro_until else None,
        "product_id": user.pro_product_id,
        "allowances": {
            kind: {"used": used(user, kind), "limit": None if pro else limit_for(kind)}
            for kind in ("sms", "scan")
        },
    }
