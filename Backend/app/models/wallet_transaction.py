from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Optional, Annotated
from datetime import datetime, timezone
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
    BORROWED = "borrowed"
    REPAYMENT_PAID = "repayment_paid"
    ADJUSTMENT = "adjustment"


class WalletTransaction(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    wallet_id: Annotated[PydanticObjectId, Indexed()]
    type: WalletTransactionType
    source: WalletTransactionSource
    reference_id: Optional[PydanticObjectId] = None
    amount: float
    balance_after: Optional[float] = None
    description: Optional[str] = None
    date: Annotated[datetime, Indexed()]
    created_at: datetime = Field(default_factory= lambda: datetime.now(timezone.utc))

    class Settings:
        name = "wallet_transactions"
        indexes = [
            [("user_id", 1)],
            [("wallet_id", 1)],
            [("user_id", 1), ("date", -1)],
            [("user_id", 1), ("type", 1)],
            [("reference_id", 1)],
        ]
