from fastapi import APIRouter, Depends, HTTPException, status, Query, UploadFile, File
from typing import Any, List, Optional
from pydantic import BaseModel
from datetime import datetime, timezone
from beanie import PydanticObjectId

from app.models.expense import Expense, Recurrence, RecurrenceCycle, PaymentMethod
from app.models.wallet import Wallet
from app.models.wallet_transaction import WalletTransactionType, WalletTransactionSource
from app.models.user import User
from app.services.cloudinary_service import CloudinaryService
from app.services.wallet_service import WalletService
from app.services.ocr_service import OCRService
from app.utils.dependencies import get_current_user
from fastapi import BackgroundTasks
from app.background.notification_tasks import schedule_notification

router = APIRouter()

class ExpenseCreateUpdate(BaseModel):
    title: str
    amount: float
    category_id: str
    date: datetime
    payment_method: PaymentMethod = PaymentMethod.CARD
    note: Optional[str] = None
    is_recurring: bool = False
    recurrence: Optional[Recurrence] = None


@router.get("", status_code=status.HTTP_200_OK)
async def get_expenses(
    skip: int = 0, 
    limit: int = 20, 
    category_id: Optional[str] = None,
    start_date: Optional[datetime] = None,
    end_date: Optional[datetime] = None,
    current_user: User = Depends(get_current_user)
) -> Any:
    """Paginated list of active expenses with optional filters."""
    query: dict[str, Any] = {"user_id": current_user.id, "is_deleted": False}
    
    if category_id:
        query["category_id"] = PydanticObjectId(category_id)
        
    if start_date or end_date:
        query["date"] = {}
        if start_date:
            query["date"]["$gte"] = start_date
        if end_date:
            query["date"]["$lte"] = end_date
            
    expenses = await Expense.find(query).sort("-date").skip(skip).limit(limit).to_list()
    return expenses


@router.get("/deleted", status_code=status.HTTP_200_OK)
async def get_deleted_expenses(current_user: User = Depends(get_current_user)) -> Any:
    """Gets soft-deleted expenses."""
    expenses = await Expense.find(
        Expense.user_id == current_user.id, 
        Expense.is_deleted == True
    ).sort("-deleted_at").limit(50).to_list()
    return expenses


@router.post("", status_code=status.HTTP_201_CREATED)
async def create_expense(req: ExpenseCreateUpdate, background_tasks: BackgroundTasks, current_user: User = Depends(get_current_user)) -> Any:
    """Creates an expense and automatically deducts from default wallet."""
    user_id = str(current_user.id)

    wallet = await Wallet.find_one(
        Wallet.user_id == current_user.id, 
        Wallet.is_default == True
    )
    if not wallet:
        raise HTTPException(status_code=404, detail="Default wallet not found")

    expense = Expense(
        user_id=current_user.id,
        wallet_id=wallet.id,
        title=req.title,
        amount=req.amount,
        category_id=PydanticObjectId(req.category_id),
        date=req.date,
        payment_method=req.payment_method,
        note=req.note,
        is_recurring=req.is_recurring,
        recurrence=req.recurrence
    )
    await expense.insert()

    # Deduct wallet
    await WalletService.create_transaction(
        user_id=user_id,
        wallet_id=str(wallet.id),
        amount=req.amount,
        txn_type=WalletTransactionType.DEBIT,
        source=WalletTransactionSource.EXPENSE,
        reference_id=str(expense.id),
        description=f"Expense: {req.title}"
    )

    if current_user.notification_preferences.expense_saved:
        schedule_notification(
            background_tasks,
            user=current_user,
            type="expense_saved",
            title="Expense Saved",
            body=f"₹{req.amount} for {req.title} added successfully.",
            payload={"expense_id": str(expense.id)},
            is_critical=False
        )

    return expense


@router.get("/{expense_id}", status_code=status.HTTP_200_OK)
async def get_expense(expense_id: str, current_user: User = Depends(get_current_user)) -> Any:
    expense = await Expense.get(expense_id)
    if not expense or expense.user_id != current_user.id or expense.is_deleted:
        raise HTTPException(status_code=404, detail="Expense not found")
    return expense


@router.put("/{expense_id}", status_code=status.HTTP_200_OK)
async def update_expense(expense_id: str, req: ExpenseCreateUpdate, current_user: User = Depends(get_current_user)) -> Any:
    """Updates the expense and dynamically adjusts the wallet's traced transaction."""
    expense = await Expense.get(expense_id)
    if not expense or expense.user_id != current_user.id or expense.is_deleted:
        raise HTTPException(status_code=404, detail="Expense not found")

    expense.title = req.title
    expense.amount = req.amount
    expense.category_id = PydanticObjectId(req.category_id)
    expense.date = req.date
    expense.payment_method = req.payment_method
    expense.note = req.note
    expense.is_recurring = req.is_recurring
    expense.recurrence = req.recurrence
    
    await expense.save()

    # Find matching WalletTransaction to sync the amount
    from app.models.wallet_transaction import WalletTransaction
    txn = await WalletTransaction.find_one(WalletTransaction.reference_id == expense.id)
    if txn:
        txn.amount = req.amount
        txn.description = f"Expense: {req.title}"
        await txn.save()

    return expense


@router.delete("/{expense_id}", status_code=status.HTTP_200_OK)
async def delete_expense(expense_id: str, current_user: User = Depends(get_current_user)) -> Any:
    """Soft-deletes the expense and reverses its wallet transaction."""
    expense = await Expense.get(expense_id)
    if not expense or expense.user_id != current_user.id or expense.is_deleted:
        raise HTTPException(status_code=404, detail="Expense not found")

    expense.is_deleted = True
    expense.deleted_at = datetime.now(timezone.utc)
    await expense.save()

    # Reverse wallet trace (Delete the debit)
    from app.models.wallet_transaction import WalletTransaction
    txn = await WalletTransaction.find_one(WalletTransaction.reference_id == expense.id)
    if txn:
        await txn.delete()

    return {"message": "Expense soft-deleted and wallet debits reversed."}


@router.post("/{expense_id}/restore", status_code=status.HTTP_200_OK)
async def restore_expense(expense_id: str, current_user: User = Depends(get_current_user)) -> Any:
    """Restores a soft-deleted expense, and re-applies the wallet debit."""
    expense = await Expense.get(expense_id)
    if not expense or expense.user_id != current_user.id or not expense.is_deleted:
        raise HTTPException(status_code=404, detail="Valid soft-deleted expense not found")

    expense.is_deleted = False
    expense.deleted_at = None
    await expense.save()

    user_id = str(current_user.id)

    # Re-apply debit
    await WalletService.create_transaction(
        user_id=user_id,
        wallet_id=str(expense.wallet_id),
        amount=expense.amount,
        txn_type=WalletTransactionType.DEBIT,
        source=WalletTransactionSource.EXPENSE,
        reference_id=str(expense.id),
        description=f"Expense: {expense.title}"
    )

    return {"message": "Expense restored."}


@router.post("/{expense_id}/bill", status_code=status.HTTP_200_OK)
async def upload_bill(expense_id: str, file: UploadFile = File(...), current_user: User = Depends(get_current_user)) -> Any:
    """Uploads bill to Cloudinary and executes async OCR parsing."""
    expense = await Expense.get(expense_id)
    if not expense or expense.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Expense not found")

    upload_result = await CloudinaryService.upload_expense_bill(
        file=file,
        user_id=str(current_user.id),
        expense_id=str(expense.id),
    )
    secure_url = upload_result["secure_url"]
    thumbnail_url = upload_result.get("secure_url")

    expense.bill_url = secure_url
    expense.bill_thumbnail_url = thumbnail_url
    await expense.save()

    # Async execute OCR on the image
    ocr_result = await OCRService.extract_bill_data(secure_url)

    return {
        "message": "Bill uploaded successfully", 
        "bill_url": secure_url, 
        "bill_thumbnail_url": thumbnail_url,
        "ocr_suggestions": ocr_result
    }

@router.delete("/{expense_id}/bill", status_code=status.HTTP_200_OK)
async def remove_bill(expense_id: str, current_user: User = Depends(get_current_user)) -> Any:
    expense = await Expense.get(expense_id)
    if not expense or expense.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Expense not found")
        
    expense.bill_url = None
    await expense.save()
    
    return {"message": "Bill removed"}
