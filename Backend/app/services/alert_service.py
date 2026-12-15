"""Alerts fired after money moves: low balance and category budgets."""
from __future__ import annotations

import logging
from datetime import datetime, timezone

from beanie import PydanticObjectId

from app.core.mongo_utils import safe_aggregate
from app.models.expense import Expense
from app.models.expense_category import ExpenseCategory
from app.models.user import User
from app.services.notification_service import NotificationService
from app.services.wallet_service import WalletService
from app.utils.money import money

logger = logging.getLogger(__name__)

_BUDGET_WARNING_PCT = 80


async def check_low_balance(user: User, wallet_id: PydanticObjectId) -> None:
    """At most one low-balance alert per day, however many expenses cause it."""
    try:
        if not user.notification_preferences.low_balance:
            return
        balance = await WalletService.compute_balance(str(user.id), str(wallet_id))
        if balance >= user.low_balance_threshold:
            return
        today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
        await NotificationService.dispatch(
            user=user,
            type="low_balance",
            title="Low balance",
            body=f"Your balance is {money(balance, user.currency)}, below your {money(user.low_balance_threshold, user.currency)} limit.",
            payload={"wallet_id": str(wallet_id)},
            dedupe_key=f"low_balance:{today}",
        )
    except Exception:
        logger.exception("Low-balance check failed for user %s", user.id)


async def month_spent(user_id: PydanticObjectId, category_id: PydanticObjectId) -> float:
    now = datetime.now(timezone.utc)
    rows = await safe_aggregate(
        Expense.get_pymongo_collection(),
        [
            {"$match": {
                "user_id": user_id,
                "category_id": category_id,
                "is_deleted": False,
                "date": {"$gte": datetime(now.year, now.month, 1)},
            }},
            {"$group": {"_id": None, "total": {"$sum": "$amount"}}},
        ],
    )
    return float(rows[0]["total"]) if rows else 0.0


async def check_budget(user: User, category_id: PydanticObjectId) -> None:
    """Warn once a month at 80% of a category budget, and once when it is passed."""
    try:
        budget = user.category_budgets.get(str(category_id))
        if not budget or not user.notification_preferences.budget_warnings:
            return

        spent = await month_spent(user.id, category_id)
        pct = spent / budget * 100
        if pct < _BUDGET_WARNING_PCT:
            return

        category = await ExpenseCategory.get(category_id)
        name = category.name if category else "This category"
        month = datetime.now(timezone.utc).strftime("%Y-%m")
        payload = {"category_id": str(category_id)}
        if pct >= 100:
            await NotificationService.dispatch(
                user=user,
                type="budget_exceeded",
                title=f"{name} budget exceeded",
                body=f"You've spent {money(spent, user.currency)} of your {money(budget, user.currency)} budget.",
                payload=payload,
                dedupe_key=f"budget:{category_id}:{month}:100",
            )
        else:
            await NotificationService.dispatch(
                user=user,
                type="budget_warning",
                title=f"{name} budget at {int(pct)}%",
                body=f"You've spent {money(spent, user.currency)} of your {money(budget, user.currency)} budget.",
                payload=payload,
                dedupe_key=f"budget:{category_id}:{month}:80",
            )
    except Exception:
        logger.exception("Budget check failed for user %s", user.id)
