"""Contact document model — borrow/lend contact book."""
from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Optional
from datetime import datetime


class Contact(Document):
    user_id: Indexed(PydanticObjectId)
    name: str
    phone: str
    photo_url: Optional[str] = None
    net_balance: float = 0.0
    created_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "contacts"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("phone", 1)],
            [("user_id", 1), ("net_balance", -1)],
        ]
