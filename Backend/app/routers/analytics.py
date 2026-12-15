"""Analytics router: Home summary, Overview, Categories, Trends and Subscriptions tabs."""
from __future__ import annotations

import logging
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, Iterable, List, Optional, Tuple

from fastapi import APIRouter, Depends, HTTPException

from app.core.mongo_utils import safe_aggregate
from app.models import (
    Contact, Expense, ExpenseCategory, IncomeEntry, Subscription, SubscriptionStatus, User,
    WalletTransaction, WalletTransactionSource,
)
from app.services.wallet_service import WalletService
from app.utils.money import money
from app.utils.dates import advance_billing, as_utc, start_of_day
from app.utils.dependencies import get_current_user

logger = logging.getLogger(__name__)
router = APIRouter()

_WEEKDAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
_WEEKDAY_WINDOW_DAYS = 90
_RENEWAL_CALENDAR_DAYS = 60
_MONTHS_OF_TRENDS = 6
_BUDGET_WARNING_PCT = 80


def _now() -> datetime:
    """Current UTC time, naive like the dates MongoDB hands back, so they can be compared."""
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _month_range(year: int, month: int) -> Tuple[datetime, datetime]:
    start = datetime(year, month, 1)
    end = datetime(year + 1, 1, 1) if month == 12 else datetime(year, month + 1, 1)
    return start, end


def _months_back(now: datetime, count: int) -> List[Tuple[int, int]]:
    """(year, month) for the last ``count`` months, oldest first, ending with this one."""
    months = []
    year, month = now.year, now.month
    for _ in range(count):
        months.append((year, month))
        month -= 1
        if month == 0:
            year, month = year - 1, 12
    return list(reversed(months))


def _resolve_range(
    month: Optional[int], year: Optional[int],
    start_date: Optional[datetime], end_date: Optional[datetime],
) -> Tuple[datetime, datetime]:
    """A custom start/end (end day included) wins over month/year, which default to now."""
    if start_date and end_date:
        if end_date < start_date:
            raise HTTPException(status_code=400, detail="end_date cannot be before start_date")
        return (
            start_date.replace(tzinfo=None),
            end_date.replace(tzinfo=None, hour=0, minute=0, second=0, microsecond=0) + timedelta(days=1),
        )
    now = _now()
    try:
        return _month_range(year or now.year, month or now.month)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail="Invalid month or year.") from exc


async def _expense_groups(
    user: User, start: Optional[datetime], end: Optional[datetime], group_by: Any
) -> List[Dict[str, Any]]:
    """Total and count of the user's expenses per group, biggest total first."""
    match: Dict[str, Any] = {"user_id": user.id, "is_deleted": False}
    if start or end:
        match["date"] = {**({"$gte": start} if start else {}), **({"$lt": end} if end else {})}
    return await safe_aggregate(
        Expense.get_pymongo_collection(),
        [
            {"$match": match},
            {"$group": {"_id": group_by, "total": {"$sum": "$amount"}, "count": {"$sum": 1}}},
            {"$sort": {"total": -1}},
        ],
    )


async def _income_total(user: User, start: datetime, end: datetime) -> float:
    rows = await safe_aggregate(
        IncomeEntry.get_pymongo_collection(),
        [
            {"$match": {"user_id": user.id, "date": {"$gte": start, "$lt": end}}},
            {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
        ],
    )
    return float(rows[0]["total"]) if rows else 0.0


async def _category_lookup(ids: Iterable[Any]) -> Dict[Any, ExpenseCategory]:
    wanted = [i for i in ids if i is not None]
    if not wanted:
        return {}
    return {c.id: c for c in await ExpenseCategory.find({"_id": {"$in": wanted}}).to_list()}


def _percent(part: float, whole: float) -> float:
    return round(part / whole * 100, 1) if whole > 0 else 0.0


def _change_pct(current: float, previous: float) -> float:
    return round((current - previous) / previous * 100, 1) if previous > 0 else 0.0


def _category_rows(rows: List[Dict[str, Any]], cats: Dict[Any, ExpenseCategory]) -> List[Dict[str, Any]]:
    grand_total = sum(r["total"] for r in rows)
    result = []
    for row in rows:
        cat = cats.get(row["_id"])
        result.append({
            "category_id": str(row["_id"]) if row["_id"] else "uncategorized",
            "name": cat.name if cat else "Unknown",
            "icon": cat.icon if cat else "category",
            "color": cat.color if cat else "#6B7280",
            "total": row["total"],
            "count": row["count"],
            "percentage": _percent(row["total"], grand_total),
        })
    return result


# ── Home ────────────────────────────────────────────────────────────────


async def _budget_rows(user: User, start: datetime, end: datetime) -> List[Dict[str, Any]]:
    """Budget against spending for every category with a budget, closest to the limit first."""
    if not user.category_budgets:
        return []
    spent = {
        str(r["_id"]): r["total"] for r in await _expense_groups(user, start, end, "$category_id")
    }
    categories = await ExpenseCategory.find(
        {"$or": [{"is_default": True}, {"user_id": user.id}]}
    ).to_list()
    rows = []
    for category in categories:
        budget = user.category_budgets.get(str(category.id))
        if not budget:
            continue
        used = spent.get(str(category.id), 0.0)
        pct = _percent(used, budget)
        rows.append({
            "category_id": str(category.id),
            "name": category.name,
            "icon": category.icon,
            "color": category.color,
            "budget": budget,
            "spent": used,
            "remaining": budget - used,
            "percentage": pct,
            "status": "exceeded" if pct >= 100 else "warning" if pct >= _BUDGET_WARNING_PCT else "ok",
        })
    return sorted(rows, key=lambda r: r["percentage"], reverse=True)


@router.get("/home")
async def home_summary(current_user: User = Depends(get_current_user)) -> Dict[str, Any]:
    """Everything the Home screen shows, in one call."""
    now = _now()
    start, end = _month_range(now.year, now.month)
    user_id = str(current_user.id)

    wallet = await WalletService.default_wallet(current_user.id)
    balance = income = spent = 0.0
    recent: List[WalletTransaction] = []
    if wallet:
        balance = await WalletService.compute_balance(user_id, str(wallet.id))
        stats = await WalletService.compute_monthly_stats(user_id, str(wallet.id), now.year, now.month)
        income, spent = stats["income"], stats["spent"]
        recent = await WalletTransaction.find(
            WalletTransaction.wallet_id == wallet.id
        ).sort("-date").limit(5).to_list()

    budgets = await _budget_rows(current_user, start, end)
    total_budget = sum(b["budget"] for b in budgets)
    budgeted_spent = sum(b["spent"] for b in budgets)

    category_rows = await _expense_groups(current_user, start, end, "$category_id")
    top = category_rows[:3]
    subscriptions = await Subscription.find(
        {"user_id": current_user.id, "status": SubscriptionStatus.ACTIVE}
    ).to_list()
    contacts = await Contact.find(Contact.user_id == current_user.id).to_list()

    return {
        "balance": balance,
        "low_balance_threshold": current_user.low_balance_threshold,
        "is_low_balance": balance < current_user.low_balance_threshold,
        "income_this_month": income,
        "spent_this_month": spent,
        "budget": {
            "total_budget": total_budget,
            "spent": budgeted_spent,
            "percentage": _percent(budgeted_spent, total_budget),
            "has_budgets": bool(budgets),
        },
        "subscription_monthly_burn": round(sum(s.monthly_cost for s in subscriptions), 2),
        "ledger": {
            "you_are_owed": sum(max(c.net_balance, 0.0) for c in contacts),
            "you_owe": abs(sum(min(c.net_balance, 0.0) for c in contacts)),
        },
        "top_categories": _category_rows(top, await _category_lookup(r["_id"] for r in top)),
        "recent_transactions": [t.model_dump(mode="json", by_alias=True) for t in recent],
    }


@router.get("/budget-status")
async def budget_status(current_user: User = Depends(get_current_user)) -> List[Dict[str, Any]]:
    """This month's budget against spending, per category."""
    now = _now()
    start, end = _month_range(now.year, now.month)
    return await _budget_rows(current_user, start, end)


# ── Overview tab ────────────────────────────────────────────────────────


@router.get("/overview")
async def analytics_overview(
    month: Optional[int] = None,
    year: Optional[int] = None,
    start_date: Optional[datetime] = None,
    end_date: Optional[datetime] = None,
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    """Spent, income and net for a month or a custom range, compared with the period before."""
    start, end = _resolve_range(month, year, start_date, end_date)

    rows = await _expense_groups(current_user, start, end, None)
    total_spent = rows[0]["total"] if rows else 0.0
    total_income = await _income_total(current_user, start, end)

    if start_date and end_date:
        previous_start, previous_end = start - (end - start), start
    else:
        last_month_end = start - timedelta(days=1)
        previous_start, previous_end = _month_range(last_month_end.year, last_month_end.month)
    previous = await _expense_groups(current_user, previous_start, previous_end, None)
    previous_spent = previous[0]["total"] if previous else 0.0

    return {
        "month": start.month,
        "year": start.year,
        "total_spent": total_spent,
        "total_income": total_income,
        "net_balance": total_income - total_spent,
        "expense_count": rows[0]["count"] if rows else 0,
        "prev_month_spent": previous_spent,
        "change_pct": _change_pct(total_spent, previous_spent),
    }


@router.get("/payment-methods")
async def by_payment_method(
    month: Optional[int] = None,
    year: Optional[int] = None,
    start_date: Optional[datetime] = None,
    end_date: Optional[datetime] = None,
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    """Spending per payment method, for the Overview tab's bar chart."""
    start, end = _resolve_range(month, year, start_date, end_date)
    rows = await _expense_groups(current_user, start, end, "$payment_method")
    grand_total = sum(r["total"] for r in rows)
    return {
        "grand_total": grand_total,
        "methods": [
            {
                "method": r["_id"],
                "total": r["total"],
                "count": r["count"],
                "percentage": _percent(r["total"], grand_total),
            }
            for r in rows
        ],
    }


@router.get("/daily")
async def daily_analytics(
    month: Optional[int] = None,
    year: Optional[int] = None,
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    """Day-by-day spending for a month."""
    start, end = _resolve_range(month, year, None, None)
    rows = await _expense_groups(current_user, start, end, {"$dayOfMonth": "$date"})
    return {
        "month": start.month,
        "year": start.year,
        "daily": sorted(
            ({"day": r["_id"], "total": r["total"], "count": r["count"]} for r in rows),
            key=lambda d: d["day"],
        ),
    }


# ── Categories tab ──────────────────────────────────────────────────────


@router.get("/by-category")
async def by_category(
    month: Optional[int] = None,
    year: Optional[int] = None,
    start_date: Optional[datetime] = None,
    end_date: Optional[datetime] = None,
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    """Spending per category with percentages."""
    start, end = _resolve_range(month, year, start_date, end_date)
    rows = await _expense_groups(current_user, start, end, "$category_id")
    return {
        "month": start.month,
        "year": start.year,
        "grand_total": sum(r["total"] for r in rows),
        "categories": _category_rows(rows, await _category_lookup(r["_id"] for r in rows)),
    }


@router.get("/category-detail/{category_id}")
async def category_detail(
    category_id: str,
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    """Budget against spending, daily chart and recent expenses for one category."""
    cat = await ExpenseCategory.get(category_id)
    if not cat or not (cat.is_default or cat.user_id == current_user.id):
        raise HTTPException(status_code=404, detail="Category not found")

    now = _now()
    start, end = _month_range(now.year, now.month)
    rows = await safe_aggregate(
        Expense.get_pymongo_collection(),
        [
            {"$match": {
                "user_id": current_user.id,
                "category_id": cat.id,
                "is_deleted": False,
                "date": {"$gte": start, "$lt": end},
            }},
            {"$group": {"_id": {"$dayOfMonth": "$date"}, "total": {"$sum": "$amount"}}},
        ],
    )
    by_day = {r["_id"]: r["total"] for r in rows}
    current_spent = sum(by_day.values())
    days_tracked = (now - start).days + 1

    recent = await Expense.find({
        "user_id": current_user.id,
        "category_id": cat.id,
        "is_deleted": False,
    }).sort("-date").limit(5).to_list()

    return {
        "category_id": str(cat.id),
        "name": cat.name,
        "icon": cat.icon,
        "color": cat.color,
        "monthly_budget": current_user.category_budgets.get(str(cat.id)),
        "current_month_total": current_spent,
        "avg_daily_spend": round(current_spent / days_tracked, 1),
        "highest_spending_day": max(by_day.values(), default=0),
        "days_tracked": days_tracked,
        "recent_transactions": [
            {
                "id": str(e.id),
                "title": e.title,
                "amount": e.amount,
                "date": e.date.isoformat(),
                "icon": cat.icon,
            }
            for e in recent
        ],
        "monthly_history": [
            {"day": day, "total": by_day.get(day, 0)} for day in range(1, now.day + 1)
        ],
    }


# ── Trends tab ──────────────────────────────────────────────────────────


def _trend_summary_metrics(
    results: List[Dict[str, Any]], now: datetime, current_month_start: datetime
) -> Tuple[float, float]:
    """Average daily spend this month, and the change from last month."""
    current = float(results[-1]["expenses"] or 0.0) if results else 0.0
    previous = float(results[-2]["expenses"] or 0.0) if len(results) >= 2 else 0.0
    days_elapsed = max((now - current_month_start).days + 1, 1)
    return round(current / days_elapsed, 2), _change_pct(current, previous)


@router.get("/trends")
async def trends(current_user: User = Depends(get_current_user)) -> Dict[str, Any]:
    """Six-month comparison, highest-spending weekday, and month-over-month per category."""
    now = _now()
    months = _months_back(now, _MONTHS_OF_TRENDS)
    window_start, _ = _month_range(*months[0])

    by_month = {
        (r["_id"]["year"], r["_id"]["month"]): r["total"]
        for r in await _expense_groups(
            current_user, window_start, None, {"year": {"$year": "$date"}, "month": {"$month": "$date"}}
        )
    }
    results = []
    for year, month in months:
        start, end = _month_range(year, month)
        results.append({
            "month": month,
            "month_name": start.strftime("%b").upper(),
            "year": year,
            "expenses": float(by_month.get((year, month), 0.0)),
            "income": await _income_total(current_user, start, end),
        })

    this_start, this_end = _month_range(*months[-1])
    last_start, last_end = _month_range(*months[-2])
    this_month = {r["_id"]: r["total"] for r in await _expense_groups(current_user, this_start, this_end, "$category_id")}
    last_month = {r["_id"]: r["total"] for r in await _expense_groups(current_user, last_start, last_end, "$category_id")}
    categories = await _category_lookup({*this_month, *last_month})
    category_trends = sorted(
        (
            {
                "category_id": str(cat_id),
                "name": cat.name,
                "icon": cat.icon,
                "amount": this_month.get(cat_id, 0.0),
                "previous_amount": last_month.get(cat_id, 0.0),
                "change_pct": _change_pct(this_month.get(cat_id, 0.0), last_month.get(cat_id, 0.0)),
                "is_up": this_month.get(cat_id, 0.0) > last_month.get(cat_id, 0.0),
            }
            for cat_id, cat in categories.items()
        ),
        key=lambda c: c["amount"],
        reverse=True,
    )

    weekday_rows = await _expense_groups(
        current_user, now - timedelta(days=_WEEKDAY_WINDOW_DAYS), None, {"$dayOfWeek": "$date"}
    )
    highest = weekday_rows[0] if weekday_rows else None

    average_daily_spend, overall_change_pct = _trend_summary_metrics(results, now, this_start)
    return {
        "trends": results,
        "category_trends": category_trends,
        "average_daily_spend": average_daily_spend,
        "overall_change_pct": overall_change_pct,
        # MongoDB numbers weekdays from 1 (Sunday).
        "highest_spend_weekday": highest and {
            "day": _WEEKDAYS[highest["_id"] - 1],
            "total": highest["total"],
            "count": highest["count"],
        },
    }


@router.get("/insights")
async def get_insights(current_user: User = Depends(get_current_user)) -> List[Dict[str, Any]]:
    """Categories running at least 20% above their average of the previous 3 months."""
    now = _now()
    months = _months_back(now, 4)

    baseline: Dict[Any, float] = {}
    for year, month in months[:3]:
        start, end = _month_range(year, month)
        for row in await _expense_groups(current_user, start, end, "$category_id"):
            baseline[row["_id"]] = baseline.get(row["_id"], 0.0) + row["total"]

    start, end = _month_range(*months[3])
    current = await _expense_groups(current_user, start, end, "$category_id")
    categories = await _category_lookup(r["_id"] for r in current)

    insights = []
    for row in current:
        average = baseline.get(row["_id"], 0.0) / 3
        if average <= 0 or row["total"] <= 0:
            continue
        pct_change = (row["total"] - average) / average * 100
        if pct_change < 20:
            continue
        cat = categories.get(row["_id"])
        name = cat.name if cat else "Uncategorized"
        insights.append({
            "type": "alert",
            "title": f"{name} spending up",
            "message": (
                f"Your {name} spending is {round(pct_change)}% higher than your 3-month average. "
                f"Trimming it back could save {money(row['total'] - average, current_user.currency)} this month."
            ),
            "category": name,
            "icon": cat.icon if cat else "category",
            "color": cat.color if cat else "#6B7280",
            "pct_change": round(pct_change, 1),
            "amount": row["total"],
        })
    insights.sort(key=lambda i: i["pct_change"], reverse=True)
    return insights[:5]


# ── Subscriptions tab ───────────────────────────────────────────────────


@router.get("/subscriptions")
async def subscription_analytics(current_user: User = Depends(get_current_user)) -> Dict[str, Any]:
    """Six-month cost timeline, subscriptions by cost, and a 60-day renewal calendar."""
    now = _now()
    months = _months_back(now, _MONTHS_OF_TRENDS)
    window_start, _ = _month_range(*months[0])

    charged = await safe_aggregate(
        WalletTransaction.get_pymongo_collection(),
        [
            {"$match": {
                "user_id": current_user.id,
                "source": WalletTransactionSource.SUBSCRIPTION.value,
                "date": {"$gte": window_start},
            }},
            {"$group": {
                "_id": {"year": {"$year": "$date"}, "month": {"$month": "$date"}},
                "total": {"$sum": "$amount"},
            }},
        ],
    )
    by_month = {(r["_id"]["year"], r["_id"]["month"]): r["total"] for r in charged}

    subs = await Subscription.find({
        "user_id": current_user.id,
        "status": {"$in": [SubscriptionStatus.ACTIVE, SubscriptionStatus.TRIAL]},
    }).to_list()

    today = start_of_day(now)
    horizon = today + timedelta(days=_RENEWAL_CALENDAR_DAYS)
    renewals = []
    for sub in subs:
        when = as_utc(sub.next_billing_date)
        while when < horizon:
            if when >= today:
                renewals.append({
                    "date": when.strftime("%Y-%m-%d"),
                    "subscription_id": str(sub.id),
                    "name": sub.name,
                    "amount": sub.amount,
                })
            when = advance_billing(when, sub.cycle, sub.cycle_days)
    renewals.sort(key=lambda r: r["date"])

    active = [s for s in subs if s.status == SubscriptionStatus.ACTIVE]
    return {
        "monthly_total": round(sum(s.monthly_cost for s in active), 2),
        "timeline": [
            {
                "month": month,
                "month_name": datetime(year, month, 1).strftime("%b").upper(),
                "year": year,
                "total": by_month.get((year, month), 0.0),
            }
            for year, month in months
        ],
        "by_cost": [
            {
                "subscription_id": str(s.id),
                "name": s.name,
                "amount": s.amount,
                "cycle": s.cycle.value,
                "monthly_cost": round(s.monthly_cost, 2),
                "status": s.status.value,
                "next_billing_date": s.next_billing_date.isoformat(),
            }
            for s in sorted(subs, key=lambda s: s.monthly_cost, reverse=True)
        ],
        "renewals": renewals,
    }
