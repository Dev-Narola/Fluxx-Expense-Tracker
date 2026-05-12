from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from app.models.wallet_transaction import WalletTransactionType, WalletTransactionSource


class WalletCreate(BaseModel):
    initial_balance: float
    currency: str = "INR"


class WalletResponse(BaseModel):
    id: str = Field(alias="_id")
    user_id: str
    initial_balance: float
    currency: str
    current_balance: float  # Computed value

    class Config:
        populate_by_name = True


class WalletTransactionCreate(BaseModel):
    type: WalletTransactionType
    source: WalletTransactionSource
    ref_id: Optional[str] = None
    amount: float
    description: Optional[str] = None
    date: datetime


class WalletTransactionResponse(BaseModel):
    id: str = Field(alias="_id")
    type: WalletTransactionType
    source: WalletTransactionSource
    ref_id: Optional[str]
    amount: float
    balance_after: float
    description: Optional[str]
    date: datetime

    class Config:
        populate_by_name = True
