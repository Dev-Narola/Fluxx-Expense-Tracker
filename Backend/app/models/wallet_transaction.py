"""Wallet Transaction document model."""
from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Optional
from datetime import datetime
from enum import Enum


class WalletTransactionType(str, Enum):
    CREDIT = "credit"
    DEBIT = "debit"


class WalletTransactionSource(str, Enum):
    INCOME = "income"
    EXPENSE = "expense"
    SUBSCRIPTION = "subscription"
    LENT = "lent"
    REPAYMENT_RECEIVED = "repayment_received"
    ADJUSTMENT = "adjustment"


class WalletTransaction(Document):
    user_id: Indexed(PydanticObjectId)
    type: WalletTransactionType
    source: WalletTransactionSource
    ref_id: Optional[PydanticObjectId] = None
    amount: float
    balance_after: float
    description: Optional[str] = None
    date: Indexed(datetime)
    created_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "wallet_transactions"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("date", -1)],
            [("user_id", 1), ("type", 1)],
            [("ref_id", 1)],
        ]
