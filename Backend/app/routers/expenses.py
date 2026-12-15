import re
from datetime import datetime, timedelta, timezone
from typing import Any, Literal, Optional

from beanie import PydanticObjectId
from fastapi import APIRouter, BackgroundTasks, Depends, File, HTTPException, Query, UploadFile, status
from pydantic import BaseModel, Field

from app.background.notification_tasks import schedule_notification
from app.models import (
    Expense, ExpenseCategory, PaymentMethod, RecurrenceCycle, User, Wallet, WalletTransaction,
    WalletTransactionSource, WalletTransactionType,
)
from app.models.expense import ExpenseHistoryEntry, Recurrence
from app.services.alert_service import check_budget, check_low_balance
from app.services.cloudinary_service import CloudinaryService
from app.services import plan_service
from app.services.ocr_service import OCRService
from app.services.wallet_service import WalletService
from app.utils.dates import advance_recurrence, as_utc
from app.utils.dependencies import get_current_user
from app.utils.money import money

router = APIRouter()

_RECENTLY_DELETED_DAYS = 30
_SORT_FIELDS = {
    "date": "date", "-date": "-date", "amount": "amount", "-amount": "-amount",
    "category": "category_id",
}


class RecurrenceRequest(BaseModel):
    cycle: RecurrenceCycle = RecurrenceCycle.MONTHLY
    next_date: Optional[datetime] = None  # defaults to one cycle after the expense date


class ExpenseCreateUpdate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    amount: float = Field(gt=0)
    category_id: PydanticObjectId
    date: datetime
    payment_method: PaymentMethod = PaymentMethod.CARD
    note: Optional[str] = Field(default=None, max_length=200)
    is_recurring: bool = False
    recurrence: Optional[RecurrenceRequest] = None
    # Set when saving from a detected SMS, so that message can't be added twice.
    external_id: Optional[str] = Field(default=None, min_length=16, max_length=128)
    # The wallet it was paid from; the default wallet when not given.
    wallet_id: Optional[PydanticObjectId] = None


class RecurrenceUpdate(BaseModel):
    is_active: Optional[bool] = None
    cycle: Optional[RecurrenceCycle] = None
    next_date: Optional[datetime] = None


async def _require_visible_category(category_id: PydanticObjectId, user: User) -> None:
    category = await ExpenseCategory.get(category_id)
    if not category or not (category.is_default or category.user_id == user.id):
        raise HTTPException(status_code=422, detail="Unknown category.")


async def _get_own_expense(expense_id: str, user: User, deleted: bool = False) -> Expense:
    expense = await Expense.get(expense_id)
    if not expense or expense.user_id != user.id or expense.is_deleted != deleted:
        raise HTTPException(status_code=404, detail="Expense not found")
    return expense


def _build_recurrence(req: ExpenseCreateUpdate) -> Optional[Recurrence]:
    if not req.is_recurring:
        return None
    requested = req.recurrence or RecurrenceRequest()
    return Recurrence(
        cycle=requested.cycle,
        next_date=requested.next_date or advance_recurrence(req.date, requested.cycle),
    )


@router.get("", status_code=status.HTTP_200_OK)
async def get_expenses(
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=20, ge=1, le=1000),
    category_id: Optional[PydanticObjectId] = None,
    payment_method: Optional[PaymentMethod] = None,
    start_date: Optional[datetime] = None,
    end_date: Optional[datetime] = None,
    min_amount: Optional[float] = None,
    max_amount: Optional[float] = None,
    search: Optional[str] = Query(default=None, max_length=100),
    sort: Literal["date", "-date", "amount", "-amount", "category"] = "-date",
    current_user: User = Depends(get_current_user),
) -> Any:
    """Paginated expenses with filters, search over title and note, and sorting."""
    query: dict[str, Any] = {"user_id": current_user.id, "is_deleted": False}
    if category_id:
        query["category_id"] = category_id
    if payment_method:
        query["payment_method"] = payment_method.value
    if start_date or end_date:
        query["date"] = {
            **({"$gte": start_date} if start_date else {}),
            **({"$lte": end_date} if end_date else {}),
        }
    if min_amount is not None or max_amount is not None:
        query["amount"] = {
            **({"$gte": min_amount} if min_amount is not None else {}),
            **({"$lte": max_amount} if max_amount is not None else {}),
        }
    if search and search.strip():
        pattern = {"$regex": re.escape(search.strip()), "$options": "i"}
        query["$or"] = [{"title": pattern}, {"note": pattern}]

    return await Expense.find(query).sort(_SORT_FIELDS[sort]).skip(skip).limit(limit).to_list()


@router.get("/deleted", status_code=status.HTTP_200_OK)
async def get_deleted_expenses(current_user: User = Depends(get_current_user)) -> Any:
    """Recently deleted: expenses that can still be restored."""
    cutoff = datetime.now(timezone.utc) - timedelta(days=_RECENTLY_DELETED_DAYS)
    return await Expense.find({
        "user_id": current_user.id,
        "is_deleted": True,
        "deleted_at": {"$gte": cutoff},
    }).sort("-deleted_at").to_list()


@router.get("/recurring", status_code=status.HTTP_200_OK)
async def get_recurring_expenses(current_user: User = Depends(get_current_user)) -> Any:
    """Recurring expenses, active or paused, soonest first."""
    return await Expense.find({
        "user_id": current_user.id,
        "is_deleted": False,
        "is_recurring": True,
    }).sort("recurrence.next_date").to_list()


@router.post("", status_code=status.HTTP_201_CREATED)
async def create_expense(
    req: ExpenseCreateUpdate,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Creates an expense and deducts it from the chosen (or default) wallet."""
    wallet = await WalletService.resolve_wallet(current_user.id, req.wallet_id)
    if not wallet:
        raise HTTPException(status_code=404, detail="Default wallet not found")
    await _require_visible_category(req.category_id, current_user)
    if req.external_id and await Expense.find_one(
        Expense.user_id == current_user.id, Expense.external_id == req.external_id
    ):
        raise HTTPException(status_code=409, detail="This transaction was already added.")

    expense = Expense(
        user_id=current_user.id,
        wallet_id=wallet.id,
        title=req.title,
        amount=req.amount,
        category_id=req.category_id,
        date=req.date,
        payment_method=req.payment_method,
        note=req.note,
        is_recurring=req.is_recurring,
        recurrence=_build_recurrence(req),
        source="sms" if req.external_id else "manual",
        external_id=req.external_id,
    )
    await expense.insert()

    await WalletService.create_transaction(
        user_id=str(current_user.id),
        wallet_id=str(wallet.id),
        amount=req.amount,
        txn_type=WalletTransactionType.DEBIT,
        source=WalletTransactionSource.EXPENSE,
        reference_id=str(expense.id),
        description=f"Expense: {req.title}",
        date=req.date,
    )

    if current_user.notification_preferences.expense_saved:
        schedule_notification(
            background_tasks,
            user=current_user,
            type="expense_saved",
            title="Expense saved",
            body=f"{money(req.amount, current_user.currency)} for {req.title} added.",
            payload={"expense_id": str(expense.id)},
        )
    background_tasks.add_task(check_low_balance, current_user, wallet.id)
    background_tasks.add_task(check_budget, current_user, req.category_id)
    return expense


@router.get("/{expense_id}", status_code=status.HTTP_200_OK)
async def get_expense(expense_id: str, current_user: User = Depends(get_current_user)) -> Any:
    return await _get_own_expense(expense_id, current_user)


def _record_changes(expense: Expense, req: ExpenseCreateUpdate, when: datetime) -> None:
    """Add one history line per field the edit changes (PRD 4.3.2)."""
    pairs = {
        "title": (expense.title, req.title),
        "amount": (expense.amount, req.amount),
        "category_id": (str(expense.category_id), str(req.category_id)),
        "date": (as_utc(expense.date).isoformat(), as_utc(req.date).isoformat()),
        "payment_method": (expense.payment_method.value, req.payment_method.value),
        "note": (expense.note, req.note),
    }
    for field, (old, new) in pairs.items():
        if old != new:
            expense.history.append(
                ExpenseHistoryEntry(changed_at=when, changed_field=field, old_value=old, new_value=new)
            )


@router.put("/{expense_id}", status_code=status.HTTP_200_OK)
async def update_expense(
    expense_id: str,
    req: ExpenseCreateUpdate,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Updates the expense, keeps its wallet transaction in sync, and logs what changed."""
    expense = await _get_own_expense(expense_id, current_user)
    await _require_visible_category(req.category_id, current_user)

    now = datetime.now(timezone.utc)
    previous_category = expense.category_id
    _record_changes(expense, req, now)

    expense.title = req.title
    expense.amount = req.amount
    expense.category_id = req.category_id
    expense.date = req.date
    expense.payment_method = req.payment_method
    expense.note = req.note
    # A plain edit of a recurring expense keeps its existing schedule and any pause.
    if req.recurrence or not (req.is_recurring and expense.is_recurring):
        expense.is_recurring = req.is_recurring
        expense.recurrence = _build_recurrence(req)
    if req.wallet_id and req.wallet_id != expense.wallet_id:
        expense.wallet_id = (await WalletService.resolve_wallet(current_user.id, req.wallet_id)).id
    expense.updated_at = now
    await expense.save()

    txn = await WalletTransaction.find_one(WalletTransaction.reference_id == expense.id)
    if txn:
        if expense.wallet_id:
            txn.wallet_id = expense.wallet_id
        txn.amount = req.amount
        txn.description = f"Expense: {req.title}"
        txn.date = req.date
        await txn.save()

    if expense.wallet_id:
        background_tasks.add_task(check_low_balance, current_user, expense.wallet_id)
    background_tasks.add_task(check_budget, current_user, req.category_id)
    if previous_category != req.category_id:
        background_tasks.add_task(check_budget, current_user, previous_category)
    return expense


@router.delete("/{expense_id}", status_code=status.HTTP_200_OK)
async def delete_expense(expense_id: str, current_user: User = Depends(get_current_user)) -> Any:
    """Soft-deletes the expense and reverses its wallet transaction."""
    expense = await _get_own_expense(expense_id, current_user)
    expense.is_deleted = True
    expense.deleted_at = datetime.now(timezone.utc)
    await expense.save()
    await WalletTransaction.find(WalletTransaction.reference_id == expense.id).delete()
    return {"message": "Expense deleted."}


@router.post("/{expense_id}/restore", status_code=status.HTTP_200_OK)
async def restore_expense(
    expense_id: str,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Restores a soft-deleted expense and re-applies its wallet debit."""
    expense = await _get_own_expense(expense_id, current_user, deleted=True)

    wallet_id = expense.wallet_id
    if wallet_id is None:  # expenses saved before wallet_id was stored
        wallet = await WalletService.default_wallet(current_user.id)
        if not wallet:
            raise HTTPException(status_code=404, detail="Default wallet not found")
        wallet_id = wallet.id
        expense.wallet_id = wallet_id

    expense.is_deleted = False
    expense.deleted_at = None
    await expense.save()

    # Imported lines older than the opening balance never moved the wallet, so restoring
    # one mustn't either. See import_service.commit_items.
    wallet = await Wallet.get(wallet_id)
    predates_opening = (
        expense.source != "manual"
        and wallet is not None
        and as_utc(expense.date) < as_utc(wallet.initial_balance_set_at)
    )
    if not predates_opening:
        await WalletService.create_transaction(
            user_id=str(current_user.id),
            wallet_id=str(wallet_id),
            amount=expense.amount,
            txn_type=WalletTransactionType.DEBIT,
            source=WalletTransactionSource.EXPENSE,
            reference_id=str(expense.id),
            description=f"Expense: {expense.title}",
            date=expense.date,
        )
    background_tasks.add_task(check_low_balance, current_user, wallet_id)
    background_tasks.add_task(check_budget, current_user, expense.category_id)
    return {"message": "Expense restored."}


@router.patch("/{expense_id}/recurrence", status_code=status.HTTP_200_OK)
async def update_recurrence(
    expense_id: str,
    req: RecurrenceUpdate,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Pause or resume a recurring expense, or change its cycle or next date."""
    expense = await _get_own_expense(expense_id, current_user)
    if not expense.is_recurring or expense.recurrence is None:
        raise HTTPException(status_code=422, detail="This expense isn't recurring.")

    if req.is_active is not None:
        expense.recurrence.is_active = req.is_active
    if req.cycle is not None:
        expense.recurrence.cycle = req.cycle
    if req.next_date is not None:
        expense.recurrence.next_date = req.next_date
    expense.updated_at = datetime.now(timezone.utc)
    await expense.save()
    return expense


@router.delete("/{expense_id}/recurrence", status_code=status.HTTP_200_OK)
async def cancel_recurrence(expense_id: str, current_user: User = Depends(get_current_user)) -> Any:
    """Stop an expense recurring. Expenses it already created stay."""
    expense = await _get_own_expense(expense_id, current_user)
    expense.is_recurring = False
    expense.recurrence = None
    expense.updated_at = datetime.now(timezone.utc)
    await expense.save()
    return expense


@router.post("/{expense_id}/bill", status_code=status.HTTP_200_OK)
async def upload_bill(
    expense_id: str,
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
) -> Any:
    """Uploads a bill photo (shrunk to 800 KB if needed) and returns OCR suggestions."""
    expense = await _get_own_expense(expense_id, current_user)
    upload_result = await CloudinaryService.upload_expense_bill(
        file=file,
        user_id=str(current_user.id),
        expense_id=str(expense.id),
    )
    expense.bill_url = upload_result["secure_url"]
    expense.bill_thumbnail_url = upload_result["secure_url"]
    await expense.save()

    # The photo is always kept. Reading it costs money, so the free plan has a monthly allowance.
    suggestions = None
    scan_limit_reached = not await plan_service.use_allowance(current_user, "scan")
    if not scan_limit_reached:
        suggestions = await OCRService.extract_bill_data(expense.bill_url)
        if not suggestions:
            await plan_service.give_back(current_user.id, "scan")
    return {
        "message": "Bill uploaded successfully",
        "bill_url": expense.bill_url,
        "bill_thumbnail_url": expense.bill_thumbnail_url,
        "ocr_suggestions": suggestions,
        "scan_limit_reached": scan_limit_reached,
    }


@router.delete("/{expense_id}/bill", status_code=status.HTTP_200_OK)
async def remove_bill(expense_id: str, current_user: User = Depends(get_current_user)) -> Any:
    expense = await _get_own_expense(expense_id, current_user)
    await CloudinaryService.delete_expense_bill(str(current_user.id), str(expense.id))
    expense.bill_url = None
    expense.bill_thumbnail_url = None
    await expense.save()
    return {"message": "Bill removed"}
