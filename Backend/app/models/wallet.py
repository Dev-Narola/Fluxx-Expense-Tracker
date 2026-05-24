from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Annotated
from datetime import datetime, timezone


from enum import Enum

class WalletType(str, Enum):
    BANK = "bank"
    CASH = "cash"
    DIGITAL = "digital"
    CARD = "card"

class Wallet(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    name: str = "Main Wallet"
    wallet_type: WalletType = WalletType.BANK
    initial_balance: float = 0.0
    initial_balance_set_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    is_default: bool = False
    include_in_net_worth: bool = True
    is_direct_sync: bool = False
    currency: str = "INR"
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "wallet"
