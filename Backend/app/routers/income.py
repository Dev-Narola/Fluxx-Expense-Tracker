from fastapi import APIRouter, Depends, HTTPException, status
from typing import Any, List
from datetime import datetime
from beanie import PydanticObjectId

from app.models.income_entry import IncomeEntry, IncomeSource
from app.models.wallet import Wallet
from app.models.wallet_transaction import WalletTransactionType, WalletTransactionSource
from app.services.wallet_service import WalletService
from pydantic import BaseModel
from app.models.user import User
from app.schemas.income import IncomeUpdate
from app.utils.dependencies import get_current_user

router = APIRouter()

class IncomeCreateUpdate(BaseModel):
    title: str
    amount: float
    source: IncomeSource
    date: datetime
    note: str = ""
    transaction_type: str = "cash"

@router.post("/", status_code=status.HTTP_201_CREATED)
async def add_income(req: IncomeCreateUpdate, current_user: User = Depends(get_current_user)) -> Any:
    """Add a new income entry resulting in a wallet credit."""
    wallet = await Wallet.find_one(Wallet.user_id == current_user.id, Wallet.is_default == True)
    if not wallet:
        raise HTTPException(status_code=404, detail="Wallet not found")

    income = IncomeEntry(
        user_id=current_user.id,
        title=req.title,
        amount=req.amount,
        source=req.source,
        date=req.date,
        note=req.note,
        transaction_type=req.transaction_type
    )
    await income.insert()

    # Create tracing WalletTransaction
    await WalletService.create_transaction(
        user_id=str(current_user.id),
        wallet_id=str(wallet.id),
        amount=req.amount,
        txn_type=WalletTransactionType.CREDIT,
        source=WalletTransactionSource.INCOME,
        reference_id=str(income.id),
        description=f"Income: {req.title}"
    )

    return income


@router.put("/{income_id}", status_code=status.HTTP_200_OK)
async def edit_income(income_id: str, req: IncomeUpdate, current_user: User = Depends(get_current_user)) -> Any:
    """Edit an existing income (partial update) and keep its wallet transaction in sync."""
    income = await IncomeEntry.get(income_id)
    if not income or income.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Income not found")
    if req.amount is not None and req.amount <= 0:
        raise HTTPException(status_code=422, detail="Amount must be positive")

    for field, value in req.model_dump(exclude_unset=True).items():
        setattr(income, field, value)
    await income.save()

    # Find the matching WalletTransaction and update it
    from app.models.wallet_transaction import WalletTransaction
    txn = await WalletTransaction.find_one(WalletTransaction.reference_id == income.id)
    if txn:
        txn.amount = income.amount
        txn.description = f"Income: {income.title}"
        await txn.save()

    return income


@router.delete("/{income_id}", status_code=status.HTTP_200_OK)
async def delete_income(income_id: str, current_user: User = Depends(get_current_user)) -> Any:
    """Delete an income entry, reversing the credit on the wallet."""
    income = await IncomeEntry.get(income_id)
    if not income or income.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Income not found")

    # Find the corresponding transaction and delete it to erase the credit
    from app.models.wallet_transaction import WalletTransaction
    txn = await WalletTransaction.find_one(WalletTransaction.reference_id == income.id)
    if txn:
        await txn.delete()

    await income.delete()
    return {"message": "Income deleted successfully"}
