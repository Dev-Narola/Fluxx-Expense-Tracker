"""
Wallet router — list, create, adjust balance, transaction history.

`/adjust` requires PIN and writes a single ``ADJUSTMENT`` transaction
equal to the delta between the **computed** current balance and the
requested new balance. The previous version used ``initial_balance`` as
the baseline, silently corrupting the wallet on every reconciliation.
"""
from __future__ import annotations

import logging
from datetime import datetime, timezone
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import BaseModel

from app.core.limiter import limiter
from app.models.user import User
from app.models.wallet import Wallet
from app.models.wallet_transaction import (
    WalletTransaction,
    WalletTransactionSource,
    WalletTransactionType,
)
from app.services.audit_service import record_audit
from app.services.wallet_service import WalletService
from app.utils.dependencies import get_current_user
from app.utils.security import verify_password

logger = logging.getLogger(__name__)
router = APIRouter()


class AdjustBalanceRequest(BaseModel):
    new_balance: float
    pin: str
    reason: str


class InitialBalanceRequest(BaseModel):
    initial_balance: float
    name: str = "Main Wallet"


class CreateWalletRequest(BaseModel):
    name: str
    wallet_type: str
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
        try:
            balance = await WalletService.compute_balance(user_id, wallet_id)
        except Exception as exc:
            logger.error(
                "compute_balance failed for wallet %s: %s", wallet_id, exc
            )
            balance = wallet.initial_balance

        try:
            stats = await WalletService.compute_monthly_stats(
                user_id, wallet_id, now.year, now.month
            )
        except Exception as exc:
            logger.error(
                "compute_monthly_stats failed for wallet %s: %s", wallet_id, exc
            )
            stats = {"income": 0.0, "spent": 0.0}

        result.append(
            {
                "id": wallet_id,
                "name": wallet.name,
                "type": wallet.wallet_type,
                "balance": balance,
                "income": stats["income"],
                "spent": stats["spent"],
                "include_in_net_worth": wallet.include_in_net_worth,
                "is_direct_sync": wallet.is_direct_sync,
                "is_default": wallet.is_default,
            }
        )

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
    """Legacy onboarding endpoint — delegates to create_wallet."""
    return await create_wallet(
        CreateWalletRequest(
            name=req.name,
            wallet_type="bank",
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

    The previous version used ``wallet.initial_balance`` as the baseline,
    which double-counted every prior debit/credit. Fixed.
    """
    if not current_user.pin_hash:
        raise HTTPException(status_code=400, detail="Set up a PIN first.")
    if not verify_password(req.pin, current_user.pin_hash):
        raise HTTPException(status_code=401, detail="Invalid PIN")

    wallet = await Wallet.find_one(
        Wallet.user_id == current_user.id, Wallet.is_default == True
    )
    if not wallet:
        raise HTTPException(status_code=404, detail="Wallet not found")

    try:
        current_balance = await WalletService.compute_balance(
            str(current_user.id), str(wallet.id)
        )
    except Exception as exc:
        logger.exception("compute_balance failed during adjust: %s", exc)
        raise HTTPException(
            status_code=500, detail="Could not compute current balance"
        ) from exc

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


@router.get("/transactions", status_code=status.HTTP_200_OK)
async def get_wallet_transactions(
    skip: int = 0,
    limit: int = 20,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Paginated wallet transaction history."""
    wallet = await Wallet.find_one(
        Wallet.user_id == current_user.id, Wallet.is_default == True
    )
    if not wallet:
        return []

    transactions = (
        await WalletTransaction.find(WalletTransaction.wallet_id == wallet.id)
        .sort("-date")
        .skip(skip)
        .limit(limit)
        .to_list()
    )
    return transactions


@router.get("/history", status_code=status.HTTP_200_OK)
async def get_wallet_history(
    current_user: User = Depends(get_current_user),
) -> Any:
    """30-day daily snapshots for charting."""
    from app.models.wallet_transaction import WalletTransaction

    wallet = await Wallet.find_one(
        Wallet.user_id == current_user.id, Wallet.is_default == True
    )
    if not wallet:
        return []

    history = await WalletService.get_30_day_history(
        str(current_user.id), str(wallet.id)
    )
    return history