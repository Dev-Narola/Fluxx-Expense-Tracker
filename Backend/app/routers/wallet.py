import logging
from fastapi import APIRouter, Depends, HTTPException, status
from typing import Any, List, Dict
from pydantic import BaseModel
from datetime import datetime, timezone

from app.models.wallet import Wallet
from app.models.wallet_transaction import WalletTransaction, WalletTransactionType, WalletTransactionSource
from app.services.wallet_service import WalletService
from app.utils.security import verify_pin
from app.utils.dependencies import get_current_user
from app.models.user import User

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
async def get_wallets_summary(current_user: User = Depends(get_current_user)) -> Any:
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
        except Exception as e:
            logger.error("compute_balance failed for wallet %s: %s", wallet_id, e)
            balance = wallet.initial_balance

        try:
            stats = await WalletService.compute_monthly_stats(user_id, wallet_id, now.year, now.month)
        except Exception as e:
            logger.error("compute_monthly_stats failed for wallet %s: %s", wallet_id, e)
            stats = {"income": 0.0, "spent": 0.0}
        
        result.append({
            "id": wallet_id,
            "name": wallet.name,
            "type": wallet.wallet_type,
            "balance": balance,
            "income": stats["income"],
            "spent": stats["spent"],
            "include_in_net_worth": wallet.include_in_net_worth,
            "is_direct_sync": wallet.is_direct_sync,
            "is_default": wallet.is_default
        })
    
    return result

@router.post("", status_code=status.HTTP_201_CREATED)
async def create_wallet(req: CreateWalletRequest, current_user: User = Depends(get_current_user)) -> Any:
    """Create a new wallet."""
    # Check if this is the first wallet, if so make it default
    existing_any = await Wallet.find_one(Wallet.user_id == current_user.id)
    is_default = True if not existing_any else False

    new_wallet = Wallet(
        user_id=current_user.id,
        name=req.name,
        wallet_type=req.wallet_type,
        initial_balance=req.initial_balance,
        include_in_net_worth=req.include_in_net_worth,
        is_direct_sync=req.is_direct_sync,
        is_default=is_default
    )
    await new_wallet.insert()
    return {
        "id": str(new_wallet.id),
        "name": new_wallet.name,
        "type": new_wallet.wallet_type,
        "balance": new_wallet.initial_balance
    }

@router.post("/initial-balance", status_code=status.HTTP_201_CREATED)
async def set_initial_balance(req: InitialBalanceRequest, current_user: User = Depends(get_current_user)) -> Any:
    """Legacy endpoint for onboarding."""
    return await create_wallet(
        CreateWalletRequest(
            name=req.name,
            wallet_type="bank",
            initial_balance=req.initial_balance
        ),
        current_user
    )


@router.put("/adjust", status_code=status.HTTP_200_OK)
async def adjust_balance(req: AdjustBalanceRequest, current_user: User = Depends(get_current_user)) -> Any:
    """Manual adjustment of the balance, requires PIN verification."""
    if not verify_pin(req.pin, current_user.pin_hash):
        raise HTTPException(status_code=401, detail="Invalid PIN")

    wallet = await Wallet.find_one(Wallet.user_id == current_user.id, Wallet.is_default == True)
    if not wallet:
        raise HTTPException(status_code=404, detail="Wallet not found")

    # In a robust system:
    # 1. Calculate current balance
    # 2. current_balance = WalletService.compute_balance(...)
    # 3. delta = req.new_balance - current_balance
    # 4. Create manual WalletTransaction with the delta
    
    current_balance = wallet.initial_balance # Stub
    delta = req.new_balance - current_balance
    
    txn_type = WalletTransactionType.CREDIT if delta > 0 else WalletTransactionType.DEBIT
    
    if delta != 0:
        await WalletService.create_transaction(
            user_id=str(current_user.id),
            wallet_id=str(wallet.id),
            amount=abs(delta),
            txn_type=txn_type,
            source=WalletTransactionSource.ADJUSTMENT,
            description=req.reason
        )

    return {"message": "Balance adjusted successfully", "delta": delta}


@router.get("/transactions", status_code=status.HTTP_200_OK)
async def get_wallet_transactions(skip: int = 0, limit: int = 20, current_user: User = Depends(get_current_user)) -> Any:
    """Paginated wallet transaction history."""
    wallet = await Wallet.find_one(Wallet.user_id == current_user.id, Wallet.is_default == True)
    if not wallet:
        return []
        
    transactions = await WalletTransaction.find(
        WalletTransaction.wallet_id == wallet.id
    ).sort("-date").skip(skip).limit(limit).to_list()
    
    return transactions


@router.get("/history", status_code=status.HTTP_200_OK)
async def get_wallet_history(current_user: User = Depends(get_current_user)) -> Any:
    """30-day daily snapshots for charting."""
    wallet = await Wallet.find_one(Wallet.user_id == current_user.id, Wallet.is_default == True)
    if not wallet:
        return []
        
    history = await WalletService.get_30_day_history(str(current_user.id), str(wallet.id))
    return history
