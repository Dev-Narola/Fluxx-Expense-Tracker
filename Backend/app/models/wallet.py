"""Wallet document model."""
from beanie import Document, Indexed
from pydantic import Field
from beanie import PydanticObjectId
from datetime import datetime


class Wallet(Document):
    user_id: Indexed(PydanticObjectId, unique=True)
    initial_balance: float
    initial_balance_set_at: datetime
    currency: str = "INR"
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "wallet"
