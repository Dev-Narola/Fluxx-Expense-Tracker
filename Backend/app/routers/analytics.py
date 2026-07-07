"""Analytics router — overview, categories, trends, daily."""
import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from typing import Optional
from datetime import datetime, timedelta, timezone
from beanie import PydanticObjectId
from app.core.mongo_utils import safe_aggregate

from app.models.expense import Expense
from app.models.expense_category import ExpenseCategory
from app.models.income_entry import IncomeEntry
from app.models.user import User
from app.utils.dependencies import get_current_user

logger = logging.getLogger(__name__)
router = APIRouter()


def _month_range(year: int, month: int):
    """Return (start, end) datetimes for a given month."""
    start = datetime(year, month, 1)
    if month == 12:
        end = datetime(year + 1, 1, 1)
    else:
        end = datetime(year, month + 1, 1)
    return start, end


def _trend_summary_metrics(
    results: list[dict],
    now: datetime,
    current_month_start: datetime,
) -> tuple[float, float]:
    """Return average daily spend and month-over-month spend change."""
    current_month_total = float(results[-1]["expenses"] or 0.0) if results else 0.0
    previous_month_total = float(results[-2]["expenses"] or 0.0) if len(results) >= 2 else 0.0
    days_elapsed = max((now - current_month_start).days + 1, 1)
    average_daily_spend = round(current_month_total / days_elapsed, 2)
    if previous_month_total > 0:
        overall_change_pct = round(
            ((current_month_total - previous_month_total) / previous_month_total) * 100,
            1,
        )
    else:
        overall_change_pct = 0.0
    return average_daily_spend, overall_change_pct


@router.get("/overview")
async def analytics_overview(
    month: Optional[int] = None,
    year: Optional[int] = None,
    current_user: User = Depends(get_current_user),
):
    """Totals for a given month (spent, income, net)."""
    try:
        now = datetime.now(timezone.utc)
        target_month = month or now.month
        target_year = year or now.year
        start, end = _month_range(target_year, target_month)

        # Total spent
        expense_pipeline = [
            {"$match": {
                "user_id": current_user.id,
                "is_deleted": False,
                "date": {"$gte": start, "$lt": end},
            }},
            {"$group": {"_id": None, "total": {"$sum": "$amount"}, "count": {"$sum": 1}}},
        ]
        expense_result = await safe_aggregate(Expense.get_pymongo_collection(), expense_pipeline)
        total_spent = expense_result[0]["total"] if expense_result else 0
        expense_count = expense_result[0]["count"] if expense_result else 0

        # Total income
        income_pipeline = [
            {"$match": {
                "user_id": current_user.id,
                "date": {"$gte": start, "$lt": end},
            }},
            {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
        ]
        income_result = await safe_aggregate(IncomeEntry.get_pymongo_collection(), income_pipeline)
        total_income = income_result[0]["total"] if income_result else 0

        net_balance = total_income - total_spent

        # Previous month comparison
        if target_month == 1:
            prev_start, prev_end = _month_range(target_year - 1, 12)
        else:
            prev_start, prev_end = _month_range(target_year, target_month - 1)

        prev_pipeline = [
            {"$match": {
                "user_id": current_user.id,
                "is_deleted": False,
                "date": {"$gte": prev_start, "$lt": prev_end},
            }},
            {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
        ]
        prev_result = await safe_aggregate(Expense.get_pymongo_collection(), prev_pipeline)
        prev_spent = prev_result[0]["total"] if prev_result else 0

        change_pct = 0.0
        if prev_spent > 0:
            change_pct = round(((total_spent - prev_spent) / prev_spent) * 100, 1)

        return {
            "month": target_month,
            "year": target_year,
            "total_spent": total_spent,
            "total_income": total_income,
            "net_balance": net_balance,
            "expense_count": expense_count,
            "prev_month_spent": prev_spent,
            "change_pct": change_pct,
        }
    except Exception as e:
        logger.exception("analytics_overview failed")
        raise HTTPException(status_code=500, detail=f"Analytics overview error: {e}")


@router.get("/by-category")
async def by_category(
    month: Optional[int] = None,
    year: Optional[int] = None,
    current_user: User = Depends(get_current_user),
):
    """Spend grouped by category with percentages."""
    try:
        now = datetime.now(timezone.utc)
        target_month = month or now.month
        target_year = year or now.year
        start, end = _month_range(target_year, target_month)

        pipeline = [
            {"$match": {
                "user_id": current_user.id,
                "is_deleted": False,
                "date": {"$gte": start, "$lt": end},
            }},
            {"$group": {
                "_id": "$category_id",
                "total": {"$sum": "$amount"},
                "count": {"$sum": 1},
            }},
            {"$sort": {"total": -1}},
        ]
        results = await safe_aggregate(Expense.get_pymongo_collection(), pipeline)

        grand_total = sum(r["total"] for r in results) if results else 0

        # Resolve category names — skip entries with null category_id
        categories = []
        for r in results:
            cat_id = r["_id"]
            if cat_id is None:
                cat_name = "Uncategorized"
                cat_icon = "category"
                cat_id_str = "uncategorized"
            else:
                try:
                    cat = await ExpenseCategory.get(cat_id)
                    cat_name = cat.name if cat else "Unknown"
                    cat_icon = cat.icon if cat else "category"
                except Exception:
                    cat_name = "Unknown"
                    cat_icon = "category"
                cat_id_str = str(cat_id)
            pct = round((r["total"] / grand_total) * 100, 1) if grand_total > 0 else 0
            categories.append({
                "category_id": cat_id_str,
                "name": cat_name,
                "icon": cat_icon,
                "total": r["total"],
                "count": r["count"],
                "percentage": pct,
            })

        return {
            "month": target_month,
            "year": target_year,
            "grand_total": grand_total,
            "categories": categories,
        }
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("by_category failed")
        raise HTTPException(status_code=500, detail=f"Category analytics error: {e}")


@router.get("/daily")
async def daily_analytics(
    month: Optional[int] = None,
    year: Optional[int] = None,
    current_user: User = Depends(get_current_user),
):
    """Day-by-day spend for a given month."""
    try:
        now = datetime.now(timezone.utc)
        target_month = month or now.month
        target_year = year or now.year
        start, end = _month_range(target_year, target_month)

        pipeline = [
            {"$match": {
                "user_id": current_user.id,
                "is_deleted": False,
                "date": {"$gte": start, "$lt": end},
            }},
            {"$group": {
                "_id": {"$dayOfMonth": "$date"},
                "total": {"$sum": "$amount"},
                "count": {"$sum": 1},
            }},
            {"$sort": {"_id": 1}},
        ]
        results = await safe_aggregate(Expense.get_pymongo_collection(), pipeline)

        daily = [{"day": r["_id"], "total": r["total"], "count": r["count"]} for r in results]

        return {
            "month": target_month,
            "year": target_year,
            "daily": daily,
        }
    except Exception as e:
        logger.exception("daily_analytics failed")
        raise HTTPException(status_code=500, detail=f"Daily analytics error: {e}")


@router.get("/trends")
async def trends(
    current_user: User = Depends(get_current_user),
):
    """Monthly comparison for the last 6 months including Income vs Expenses."""
    now = datetime.now(timezone.utc)
    results = []

    for i in range(5, -1, -1):
        month = now.month - i
        year = now.year
        while month <= 0:
            month += 12
            year -= 1
            
        start, end = _month_range(year, month)

        # Expenses
        expense_pipeline = [
            {"$match": {
                "user_id": current_user.id,
                "is_deleted": False,
                "date": {"$gte": start, "$lt": end},
            }},
            {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
        ]
        expense_res = await safe_aggregate(Expense.get_pymongo_collection(), expense_pipeline)
        total_expense = float(expense_res[0]["total"]) if expense_res and expense_res[0]["total"] is not None else 0.0

        # Income
        income_pipeline = [
            {"$match": {
                "user_id": current_user.id,
                "date": {"$gte": start, "$lt": end},
            }},
            {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
        ]
        income_res = await safe_aggregate(IncomeEntry.get_pymongo_collection(), income_pipeline)
        total_income = float(income_res[0]["total"]) if income_res and income_res[0]["total"] is not None else 0.0

        results.append({
            "month": month,
            "month_name": start.strftime("%b").upper(),
            "year": year,
            "expenses": total_expense,
            "income": total_income
        })

    # Top spending categories with month-over-month change.
    cat_trends = []
    top_cats_pipeline = [
        {"$match": {"user_id": current_user.id, "is_deleted": False}},
        {"$group": {"_id": "$category_id", "total": {"$sum": "$amount"}}},
        {"$sort": {"total": -1}},
        {"$limit": 2}
    ]
    top_cats = await safe_aggregate(
        Expense.get_pymongo_collection(), top_cats_pipeline
    )

    # Pre-resolve category docs in one query to avoid N+1 inside the loop.
    cat_ids = [tc["_id"] for tc in top_cats if tc["_id"] is not None]
    cat_docs = (
        await ExpenseCategory.find({"_id": {"$in": cat_ids}}).to_list()
        if cat_ids
        else []
    )
    cat_by_id = {str(c.id): c for c in cat_docs}

    c_start, c_end = _month_range(now.year, now.month)
    if now.month == 1:
        p_start, p_end = _month_range(now.year - 1, 12)
    else:
        p_start, p_end = _month_range(now.year, now.month - 1)

    async def _category_total(cat_id, start_dt, end_dt) -> float:
        pipe = [
            {
                "$match": {
                    "user_id": current_user.id,
                    "category_id": cat_id,
                    "is_deleted": False,
                    "date": {"$gte": start_dt, "$lt": end_dt},
                }
            },
            {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
        ]
        res = await safe_aggregate(Expense.get_pymongo_collection(), pipe)
        return float(res[0]["total"]) if res and res[0]["total"] is not None else 0.0

    for tc in top_cats:
        cat = cat_by_id.get(str(tc["_id"]))
        if cat is None:
            continue

        c_val = await _category_total(tc["_id"], c_start, c_end)
        p_val = await _category_total(tc["_id"], p_start, p_end)
        diff_pct = (
            round(((c_val - p_val) / p_val) * 100, 1) if p_val and p_val > 0 else 0.0
        )
        cat_trends.append(
            {
                "category_id": str(tc["_id"]),
                "name": cat.name,
                "icon": cat.icon,
                "amount": c_val,
                "change_pct": diff_pct,
                "is_up": diff_pct > 0,
            }
        )

    # ── Real aggregations (previously hardcoded stubs) ────────────────
    #
    # * ``average_daily_spend`` = total spent in the current month ÷ days
    #   elapsed in the month. Days-elapsed includes today.
    # * ``overall_change_pct``  = (current month - previous month) ÷
    #   previous month × 100.
    average_daily_spend, overall_change_pct = _trend_summary_metrics(
        results, now, c_start
    )

    return {
        "trends": results,
        "category_trends": cat_trends,
        "average_daily_spend": average_daily_spend,
        "overall_change_pct": overall_change_pct,
    }


@router.get("/insights")
async def get_insights(current_user: User = Depends(get_current_user)):
    """
    Rule-based spending insights.

    The previous version returned a hardcoded "Dining Out Alert" that had
    nothing to do with the user's actual data. We now compare this month's
    category spending against the trailing 3-month baseline and surface
    any category with a ≥20% jump.
    """
    now = datetime.now(timezone.utc)
    insights: list[dict] = []

    # ── Baseline: previous 3 complete months ───────────────────────
    baseline_total_by_cat: dict[str, float] = {}
    for offset in (3, 2, 1):
        m = now.month - offset
        y = now.year
        while m <= 0:
            m += 12
            y -= 1
        s, e = _month_range(y, m)
        pipeline = [
            {
                "$match": {
                    "user_id": current_user.id,
                    "is_deleted": False,
                    "date": {"$gte": s, "$lt": e},
                }
            },
            {
                "$group": {
                    "_id": "$category_id",
                    "total": {"$sum": "$amount"},
                }
            },
        ]
        rows = await safe_aggregate(Expense.get_pymongo_collection(), pipeline)
        for row in rows:
            key = str(row["_id"]) if row["_id"] is not None else "uncategorized"
            baseline_total_by_cat[key] = baseline_total_by_cat.get(key, 0.0) + row["total"]

    # Baseline average per category.
    baseline_avg = {k: v / 3.0 for k, v in baseline_total_by_cat.items() if v > 0}

    # ── Current month per-category totals ──────────────────────────
    s_now, e_now = _month_range(now.year, now.month)
    current_pipeline = [
        {
            "$match": {
                "user_id": current_user.id,
                "is_deleted": False,
                "date": {"$gte": s_now, "$lt": e_now},
            }
        },
        {
            "$group": {
                "_id": "$category_id",
                "total": {"$sum": "$amount"},
            }
        },
    ]
    current_rows = await safe_aggregate(
        Expense.get_pymongo_collection(), current_pipeline
    )

    # Pre-resolve category docs in one round-trip.
    cat_ids = [row["_id"] for row in current_rows if row["_id"] is not None]
    cats = (
        await ExpenseCategory.find({"_id": {"$in": cat_ids}}).to_list()
        if cat_ids
        else []
    )
    cat_by_id = {str(c.id): c for c in cats}

    for row in current_rows:
        cat_id = str(row["_id"]) if row["_id"] is not None else None
        current_total = float(row["total"] or 0)
        avg = baseline_avg.get(cat_id or "uncategorized", 0.0)

        if avg <= 0 or current_total <= 0:
            continue

        pct_change = ((current_total - avg) / avg) * 100
        if pct_change < 20:
            continue

        cat = cat_by_id.get(cat_id) if cat_id else None
        cat_name = cat.name if cat else "Uncategorized"
        cat_icon = cat.icon if cat else "category"
        cat_color = cat.color if cat else "#6B7280"

        est_extra = round(current_total - avg, 2)
        insights.append(
            {
                "type": "alert",
                "title": f"{cat_name} spending up",
                "message": (
                    f"Your {cat_name} spending is {round(pct_change)}% higher "
                    f"than your 3-month average. Trimming it back could save "
                    f"₹{est_extra:,.0f} this month."
                ),
                "category": cat_name,
                "icon": cat_icon,
                "color": cat_color,
                "pct_change": round(pct_change, 1),
                "amount": current_total,
            }
        )

    insights.sort(key=lambda x: x.get("pct_change", 0), reverse=True)
    return insights[:5]


@router.get("/category-detail/{category_id}")
async def category_detail(
    category_id: str,
    current_user: User = Depends(get_current_user)
):
    """Detailed stats for a specific category."""
    cat_id = PydanticObjectId(category_id)
    cat = await ExpenseCategory.get(cat_id)
    if not cat:
        return {"error": "Category not found"}

    now = datetime.now(timezone.utc)
    start, end = _month_range(now.year, now.month)

    # Current month spending
    spent_pipe = [
        {"$match": {
            "user_id": current_user.id,
            "category_id": cat_id,
            "is_deleted": False,
            "date": {"$gte": start, "$lt": end}
        }},
        {"$group": {"_id": None, "total": {"$sum": "$amount"}}}
    ]
    spent_res = await safe_aggregate(Expense.get_pymongo_collection(), spent_pipe)
    current_spent = spent_res[0]["total"] if spent_res and spent_res[0]["total"] is not None else 0
    
    # Average daily spend (this month)
    days_tracked = (now - start).days + 1
    avg_daily = round(float(current_spent) / days_tracked, 1) if days_tracked > 0 else 0

    # Highest day in current month
    highest_day_pipeline = [
        {"$match": {
            "user_id": current_user.id,
            "category_id": cat_id,
            "is_deleted": False,
            "date": {"$gte": start, "$lt": end}
        }},
        {"$group": {
            "_id": {"$dayOfMonth": "$date"},
            "total": {"$sum": "$amount"}
        }},
        {"$sort": {"total": -1}},
        {"$limit": 1}
    ]
    highest_day_res = await safe_aggregate(Expense.get_pymongo_collection(), highest_day_pipeline)
    highest_amount = highest_day_res[0]["total"] if highest_day_res else 0

    # Recent expenses for this category
    recent_expenses = await Expense.find({
        "user_id": current_user.id,
        "category_id": cat_id,
        "is_deleted": False
    }).sort("-date").limit(5).to_list()

    expenses_list = [{
        "id": str(e.id),
        "title": e.title,
        "amount": e.amount,
        "date": e.date.isoformat(),
        "icon": cat.icon
    } for e in recent_expenses]

    # Monthly history (daily spending) for trend chart
    history_pipeline = [
        {"$match": {
            "user_id": current_user.id,
            "category_id": cat_id,
            "is_deleted": False,
            "date": {"$gte": start, "$lt": end}
        }},
        {"$group": {
            "_id": {"$dayOfMonth": "$date"},
            "total": {"$sum": "$amount"}
        }},
        {"$sort": {"_id": 1}}
    ]
    history_data = await safe_aggregate(Expense.get_pymongo_collection(), history_pipeline)
    
    # Fill in zeros for days with no spending up to current day
    history_list = []
    for day in range(1, now.day + 1):
        day_val = next((item["total"] for item in history_data if item["_id"] == day), 0)
        history_list.append({"day": day, "total": day_val})

    return {
        "category_id": str(cat_id),
        "name": cat.name,
        "icon": cat.icon,
        "color": cat.color,
        "monthly_budget": cat.monthly_budget or 5000.0, # Default if not set
        "current_month_total": current_spent,
        "avg_daily_spend": avg_daily,
        "highest_spending_day": highest_amount,
        "days_tracked": (now - start).days + 1,
        "recent_transactions": expenses_list,
        "monthly_history": history_list
    }
