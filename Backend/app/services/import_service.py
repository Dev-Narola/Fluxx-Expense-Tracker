"""Turns parsed SMS and statement lines into real expenses and income."""
from __future__ import annotations

from collections import defaultdict
from datetime import datetime, timedelta
from typing import Any, Dict, List, Optional, Set

from beanie import PydanticObjectId

from app.models import (
    Expense, ExpenseCategory, IncomeEntry, IncomeSource, PaymentMethod, User, WalletTransaction,
    WalletTransactionSource, WalletTransactionType,
)
from app.services.wallet_service import WalletService
from app.utils.dates import as_utc

# Merchant words -> default category. Checked against the merchant name or narration.
_CATEGORY_KEYWORDS = {
    "Food": ("swiggy", "zomato", "dominos", "domino's", "pizza", "kfc", "mcdonald", "restaurant", "cafe", "blinkit", "zepto", "bigbasket", "grocery", "instamart"),
    "Transport": ("uber", "ola", "rapido", "irctc", "metro", "petrol", "fuel", "indigo", "redbus", "fastag", "hpcl", "bpcl", "iocl"),
    "Shopping": ("amazon", "flipkart", "myntra", "ajio", "meesho", "nykaa", "dmart", "reliance retail", "croma"),
    "Health": ("pharmacy", "apollo", "medplus", "1mg", "pharmeasy", "hospital", "clinic", "diagnostic"),
    "Entertainment": ("netflix", "hotstar", "spotify", "bookmyshow", "prime video", "pvr", "inox", "youtube"),
    "Bills": ("airtel", "jio", "vodafone", "vi prepaid", "bsnl", "electricity", "bescom", "tata power", "gas", "broadband", "recharge", "insurance", "lic", "rent"),
    "Education": ("school", "college", "udemy", "coursera", "byju", "tuition"),
}
_POSSIBLE_DUPLICATE_DAYS = 1


async def _default_categories() -> Dict[str, ExpenseCategory]:
    categories = await ExpenseCategory.find(ExpenseCategory.is_default == True).to_list()  # noqa: E712
    return {c.name: c for c in categories}


def _suggest_category(text: str, categories: Dict[str, ExpenseCategory]) -> Optional[ExpenseCategory]:
    lower = (text or "").lower()
    for name, keywords in _CATEGORY_KEYWORDS.items():
        if any(keyword in lower for keyword in keywords) and name in categories:
            return categories[name]
    return categories.get("Other")


async def existing_external_ids(user: User, ids: List[str]) -> Set[str]:
    query = {"user_id": user.id, "external_id": {"$in": ids}}
    found = await Expense.get_pymongo_collection().distinct("external_id", query)
    found += await IncomeEntry.get_pymongo_collection().distinct("external_id", query)
    return set(found)


async def annotate_for_review(user: User, items: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    """Add what the review screen needs: a suggested category, and any duplicate warnings.

    ``already_imported`` means this exact line was added before. ``possible_duplicate``
    means an expense with the same amount exists around that date, likely typed by hand.
    """
    if not items:
        return items
    categories = await _default_categories()
    imported = await existing_external_ids(user, [i["external_id"] for i in items])

    dates = [i["date"].replace(tzinfo=None) for i in items]
    window = timedelta(days=_POSSIBLE_DUPLICATE_DAYS)
    existing = await Expense.find({
        "user_id": user.id,
        "is_deleted": False,
        "date": {"$gte": min(dates) - window, "$lte": max(dates) + window},
    }).to_list()

    dates_by_amount: Dict[float, List[datetime]] = defaultdict(list)
    for expense in existing:
        dates_by_amount[expense.amount].append(expense.date.replace(tzinfo=None))

    for item in items:
        when = item["date"].replace(tzinfo=None)
        item["already_imported"] = item["external_id"] in imported
        item["possible_duplicate"] = item["type"] == "expense" and any(
            abs(other - when) <= window for other in dates_by_amount.get(item["amount"], ())
        )
        category = None
        if item["type"] == "expense":
            category = _suggest_category(
                f"{item.get('title') or ''} {item.get('note') or ''} {item.get('merchant') or ''}", categories
            )
        item["suggested_category_id"] = str(category.id) if category else None
        item["suggested_category"] = category.name if category else None
    return items


async def commit_items(
    user: User, source: str, items: List[Any], wallet_id: Any = None
) -> Dict[str, Any]:
    """Save reviewed lines into the chosen (or default) wallet. Re-sending the same
    lines adds nothing (matched on external_id)."""
    wallet = await WalletService.resolve_wallet(user.id, wallet_id)
    if wallet is None:
        raise ValueError("Set up your wallet before importing.")

    already = await existing_external_ids(user, [i.external_id for i in items])
    categories = await _default_categories()
    allowed = set(
        await ExpenseCategory.get_pymongo_collection().distinct(
            "_id", {"$or": [{"is_default": True}, {"user_id": user.id}]}
        )
    )
    opening = as_utc(wallet.initial_balance_set_at)

    expenses: List[Expense] = []
    income: List[IncomeEntry] = []
    transactions: List[WalletTransaction] = []
    touched_categories: Set[PydanticObjectId] = set()
    seen: Set[str] = set()

    for item in items:
        if item.external_id in already or item.external_id in seen:
            continue
        seen.add(item.external_id)
        record_id = PydanticObjectId()

        if item.type == "expense":
            category_id = item.category_id if item.category_id in allowed else None
            if category_id is None:
                suggested = _suggest_category(f"{item.title} {item.note or ''}", categories)
                if suggested is None:
                    raise ValueError("Default categories are missing.")
                category_id = suggested.id
            expenses.append(Expense(
                id=record_id, user_id=user.id, wallet_id=wallet.id, title=item.title,
                amount=item.amount, category_id=category_id, date=item.date,
                payment_method=item.payment_method or PaymentMethod.OTHER, note=item.note,
                source=source, external_id=item.external_id,
            ))
            touched_categories.add(category_id)
            description = f"Expense: {item.title}"
            txn_type, txn_source = WalletTransactionType.DEBIT, WalletTransactionSource.EXPENSE
        else:
            income.append(IncomeEntry(
                id=record_id, user_id=user.id, title=item.title, amount=item.amount,
                source=IncomeSource.OTHER, date=item.date, note=item.note or "",
                source_type=source, external_id=item.external_id,
            ))
            description = f"Income: {item.title}"
            txn_type, txn_source = WalletTransactionType.CREDIT, WalletTransactionSource.INCOME

        # The opening balance already includes anything older, so counting it again
        # would throw the balance off. It still shows in history and analytics.
        if as_utc(item.date) >= opening:
            transactions.append(WalletTransaction(
                user_id=user.id, wallet_id=wallet.id, type=txn_type, source=txn_source,
                reference_id=record_id, amount=item.amount, description=description, date=item.date,
            ))

    if expenses:
        await Expense.insert_many(expenses)
    if income:
        await IncomeEntry.insert_many(income)
    if transactions:
        await WalletTransaction.insert_many(transactions)

    return {
        "created_expenses": len(expenses),
        "created_income": len(income),
        "skipped_duplicates": len(items) - len(expenses) - len(income),
        "wallet_id": wallet.id,
        "touched_categories": touched_categories,
    }
