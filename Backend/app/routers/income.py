from datetime import datetime, timezone
from typing import Any, Optional

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Query, status

from app.background.notification_tasks import schedule_notification
from app.models import (
    IncomeEntry, User, WalletTransaction, WalletTransactionSource, WalletTransactionType,
)
from app.schemas.income import IncomeCreate, IncomeUpdate
from app.services.wallet_service import WalletService
from app.utils.dates import next_day_of_month
from app.utils.dependencies import get_current_user
from app.utils.money import money

router = APIRouter()


async def _get_own_income(income_id: str, user: User) -> IncomeEntry:
    income = await IncomeEntry.get(income_id)
    if not income or income.user_id != user.id:
        raise HTTPException(status_code=404, detail="Income not found")
    return income


@router.get("/", status_code=status.HTTP_200_OK)
async def list_income(
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=20, ge=1, le=1000),
    recurring: Optional[bool] = None,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Income entries, newest first. ``recurring=true`` lists the recurring ones (salary)."""
    query: dict[str, Any] = {"user_id": current_user.id}
    if recurring is not None:
        query["is_recurring"] = recurring
    return await IncomeEntry.find(query).sort("-date").skip(skip).limit(limit).to_list()


@router.post("/", status_code=status.HTTP_201_CREATED)
async def add_income(
    req: IncomeCreate,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Add an income entry, crediting the wallet. Recurring ones repeat monthly on their day."""
    wallet = await WalletService.resolve_wallet(current_user.id, req.wallet_id)
    if not wallet:
        raise HTTPException(status_code=404, detail="Wallet not found")

    day = (req.recurrence_day or req.date.day) if req.is_recurring else None
    income = IncomeEntry(
        user_id=current_user.id,
        title=req.title,
        amount=req.amount,
        source=req.source,
        date=req.date,
        note=req.note,
        wallet_id=wallet.id,
        transaction_type=req.transaction_type,
        is_recurring=req.is_recurring,
        recurrence_day=day,
        next_date=next_day_of_month(req.date, day) if day else None,
    )
    await income.insert()

    await WalletService.create_transaction(
        user_id=str(current_user.id),
        wallet_id=str(wallet.id),
        amount=req.amount,
        txn_type=WalletTransactionType.CREDIT,
        source=WalletTransactionSource.INCOME,
        reference_id=str(income.id),
        description=f"Income: {req.title}",
        date=req.date,
    )
    if current_user.notification_preferences.income_added:
        schedule_notification(
            background_tasks,
            user=current_user,
            type="income_added",
            title="Income added",
            body=f"{money(req.amount, current_user.currency)} from {req.title} was added to your wallet.",
            payload={"income_id": str(income.id)},
        )
    return income


@router.get("/{income_id}", status_code=status.HTTP_200_OK)
async def get_income(income_id: str, current_user: User = Depends(get_current_user)) -> Any:
    return await _get_own_income(income_id, current_user)


@router.put("/{income_id}", status_code=status.HTTP_200_OK)
async def edit_income(
    income_id: str, req: IncomeUpdate, current_user: User = Depends(get_current_user)
) -> Any:
    """Change any income field and keep its wallet transaction in sync."""
    income = await _get_own_income(income_id, current_user)
    was_recurring, old_day = income.is_recurring, income.recurrence_day

    changes = req.model_dump(exclude_unset=True)
    new_wallet = changes.pop("wallet_id", None)
    for field, value in changes.items():
        setattr(income, field, value)
    if new_wallet and new_wallet != income.wallet_id:
        income.wallet_id = (await WalletService.resolve_wallet(current_user.id, new_wallet)).id

    if not income.is_recurring:
        income.recurrence_day = None
        income.next_date = None
    elif not was_recurring or income.recurrence_day != old_day:
        # Only a new schedule moves the date. Edit forms resend these fields unchanged,
        # and moving it every time would skip a month's salary.
        income.recurrence_day = income.recurrence_day or income.date.day
        income.next_date = next_day_of_month(datetime.now(timezone.utc), income.recurrence_day)
    await income.save()

    txn = await WalletTransaction.find_one(WalletTransaction.reference_id == income.id)
    if txn:
        if income.wallet_id:
            txn.wallet_id = income.wallet_id
        txn.amount = income.amount
        txn.description = f"Income: {income.title}"
        txn.date = income.date
        await txn.save()
    return income


@router.delete("/{income_id}", status_code=status.HTTP_200_OK)
async def delete_income(income_id: str, current_user: User = Depends(get_current_user)) -> Any:
    """Delete an income entry and reverse its credit. Past salary entries stay."""
    income = await _get_own_income(income_id, current_user)
    await WalletTransaction.find(WalletTransaction.reference_id == income.id).delete()
    await income.delete()
    return {"message": "Income deleted successfully"}
