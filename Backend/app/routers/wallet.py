"""
Wallet router — list, create, adjust balance, transaction history.

`/adjust` requires the PIN and writes one ``ADJUSTMENT`` transaction equal to the
difference between the computed balance and the requested one.
"""
from __future__ import annotations

import logging
import re
from datetime import datetime, timezone
from typing import Any, Literal, Optional

from beanie import PydanticObjectId
from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from pydantic import BaseModel, Field

from app.core.limiter import limiter
from app.models import (
    Expense, PaymentMethod, User, Wallet, WalletTransaction, WalletTransactionSource,
    WalletTransactionType,
)
from app.models.wallet import WalletType
from app.services.audit_service import record_audit
from app.services.pin_service import check_pin
from app.services.wallet_service import WalletService
from app.utils.dependencies import get_current_user

logger = logging.getLogger(__name__)
router = APIRouter()


class AdjustBalanceRequest(BaseModel):
    new_balance: float
    pin: str
    reason: str
    wallet_id: Optional[PydanticObjectId] = None  # default wallet when not given


class InitialBalanceRequest(BaseModel):
    initial_balance: float
    name: str = "Main Wallet"


class UpdateWalletRequest(BaseModel):
    """Only what is sent changes."""

    name: Optional[str] = Field(default=None, min_length=1, max_length=50)
    wallet_type: Optional[WalletType] = None
    include_in_net_worth: Optional[bool] = None


class CreateWalletRequest(BaseModel):
    name: str = Field(min_length=1, max_length=50)
    wallet_type: WalletType
    initial_balance: float
    include_in_net_worth: bool = True
    is_direct_sync: bool = False


@router.get("", status_code=status.HTTP_200_OK)
async def get_wallets_summary(
    current_user: User = Depends(get_current_user),
) -> Any:
    """Get all wallets with their current balances and stats."""
    wallets = await Wallet.find(Wallet.user_id == current_user.id).to_list()
    if not wallets:
        return []

    now = datetime.now(timezone.utc)
    user_id = str(current_user.id)
    result = []
    for wallet in wallets:
        wallet_id = str(wallet.id)
        balance = await WalletService.compute_balance(user_id, wallet_id)
        stats = await WalletService.compute_monthly_stats(user_id, wallet_id, now.year, now.month)
        result.append({
            "id": wallet_id,
            "name": wallet.name,
            "type": wallet.wallet_type,
            "balance": balance,
            "income": stats["income"],
            "spent": stats["spent"],
            "include_in_net_worth": wallet.include_in_net_worth,
            "is_direct_sync": wallet.is_direct_sync,
            "is_default": wallet.is_default,
            "low_balance_threshold": current_user.low_balance_threshold,
            "is_low": balance < current_user.low_balance_threshold,
        })
    return result


@router.post("", status_code=status.HTTP_201_CREATED)
async def create_wallet(
    req: CreateWalletRequest,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Create a new wallet. First wallet is auto-marked default."""
    existing_any = await Wallet.find_one(Wallet.user_id == current_user.id)
    is_default = existing_any is None

    new_wallet = Wallet(
        user_id=current_user.id,
        name=req.name,
        wallet_type=req.wallet_type,
        initial_balance=req.initial_balance,
        include_in_net_worth=req.include_in_net_worth,
        is_direct_sync=req.is_direct_sync,
        is_default=is_default,
    )
    await new_wallet.insert()
    return {
        "id": str(new_wallet.id),
        "name": new_wallet.name,
        "type": new_wallet.wallet_type,
        "balance": new_wallet.initial_balance,
    }


@router.post("/initial-balance", status_code=status.HTTP_201_CREATED)
async def set_initial_balance(
    req: InitialBalanceRequest,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Onboarding: creates the first wallet. Set once, so repeating it (say after a
    reinstall) returns the existing wallet instead of adding a second one."""
    existing = await WalletService.default_wallet(current_user.id)
    if existing:
        return {
            "id": str(existing.id),
            "name": existing.name,
            "type": existing.wallet_type,
            "balance": await WalletService.compute_balance(str(current_user.id), str(existing.id)),
        }
    return await create_wallet(
        CreateWalletRequest(
            name=req.name,
            wallet_type=WalletType.BANK,
            initial_balance=req.initial_balance,
        ),
        current_user,
    )


@router.put("/adjust", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def adjust_balance(
    request: Request,
    req: AdjustBalanceRequest,
    current_user: User = Depends(get_current_user),
) -> Any:
    """
    Manual balance reconciliation.

    1. Verify PIN.
    2. Look up the default wallet.
    3. Compute the *actual* current balance from the transaction log.
    4. Write a single ``ADJUSTMENT`` transaction equal to the delta.
    """
    await check_pin(request, current_user, req.pin)

    wallet = await WalletService.resolve_wallet(current_user.id, req.wallet_id)
    if not wallet:
        raise HTTPException(status_code=404, detail="Wallet not found")

    current_balance = await WalletService.compute_balance(str(current_user.id), str(wallet.id))

    delta = round(req.new_balance - current_balance, 2)
    if delta == 0:
        return {
            "message": "No adjustment needed — balance already matches.",
            "delta": 0.0,
            "current_balance": current_balance,
        }

    txn_type = (
        WalletTransactionType.CREDIT if delta > 0 else WalletTransactionType.DEBIT
    )
    await WalletService.create_transaction(
        user_id=str(current_user.id),
        wallet_id=str(wallet.id),
        amount=abs(delta),
        txn_type=txn_type,
        source=WalletTransactionSource.ADJUSTMENT,
        description=req.reason or "Manual adjustment",
    )
    await record_audit(
        request,
        current_user.id,
        "wallet.adjust",
        wallet_id=str(wallet.id),
        previous_balance=current_balance,
        new_balance=req.new_balance,
        delta=delta,
        reason=req.reason,
    )

    return {
        "message": "Balance adjusted successfully.",
        "delta": delta,
        "previous_balance": current_balance,
        "new_balance": req.new_balance,
    }


async def _resolve_wallet(wallet_id: Optional[str], user: User) -> Optional[Wallet]:
    """The requested wallet if it belongs to the user, otherwise their default one."""
    return await WalletService.resolve_wallet(user.id, wallet_id)


@router.get("/transactions", status_code=status.HTTP_200_OK)
async def get_wallet_transactions(
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=20, ge=1, le=1000),
    wallet_id: Optional[str] = None,
    type: Optional[WalletTransactionType] = None,
    start_date: Optional[datetime] = None,
    end_date: Optional[datetime] = None,
    min_amount: Optional[float] = None,
    max_amount: Optional[float] = None,
    search: Optional[str] = Query(default=None, max_length=100),
    category_id: Optional[PydanticObjectId] = None,
    payment_method: Optional[PaymentMethod] = None,
    sort: Literal["date", "-date", "amount", "-amount"] = "-date",
    current_user: User = Depends(get_current_user),
) -> Any:
    """Paginated transaction history with filters. The home feed and transactions screen use this."""
    wallet = await _resolve_wallet(wallet_id, current_user)
    if not wallet:
        return []

    query: dict[str, Any] = {"wallet_id": wallet.id}
    if type:
        query["type"] = type.value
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
        query["description"] = {"$regex": re.escape(search.strip()), "$options": "i"}
    if category_id or payment_method:
        # Only expenses carry these, so this narrows the feed to matching expenses.
        expense_query: dict[str, Any] = {"user_id": current_user.id, "is_deleted": False}
        if category_id:
            expense_query["category_id"] = category_id
        if payment_method:
            expense_query["payment_method"] = payment_method.value
        ids = await Expense.get_pymongo_collection().distinct("_id", expense_query)
        query["reference_id"] = {"$in": ids}

    return await WalletTransaction.find(query).sort(sort).skip(skip).limit(limit).to_list()


@router.get("/history", status_code=status.HTTP_200_OK)
async def get_wallet_history(
    wallet_id: Optional[str] = None,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Closing balance for each of the last 30 days, oldest first: [{date, balance}]."""
    wallet = await _resolve_wallet(wallet_id, current_user)
    if not wallet:
        return []
    return await WalletService.get_30_day_history(str(current_user.id), str(wallet.id))


# Declared last so the fixed paths above (/adjust, /transactions, /history) match first.
@router.put("/{wallet_id}", status_code=status.HTTP_200_OK)
async def update_wallet(
    wallet_id: str,
    req: UpdateWalletRequest,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Rename a wallet, change its type, or take it in or out of net worth."""
    wallet = await WalletService.resolve_wallet(current_user.id, wallet_id)
    for field, value in req.model_dump(exclude_unset=True, exclude_none=True).items():
        setattr(wallet, field, value)
    wallet.updated_at = datetime.now(timezone.utc)
    await wallet.save()
    return {
        "id": str(wallet.id),
        "name": wallet.name,
        "type": wallet.wallet_type,
        "include_in_net_worth": wallet.include_in_net_worth,
        "is_default": wallet.is_default,
    }
