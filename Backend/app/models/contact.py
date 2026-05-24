from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Optional, Annotated
from datetime import datetime, timezone


class Contact(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    name: str
    phone: str
    photo_url: Optional[str] = None
    net_balance: float = 0.0
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "contacts"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("phone", 1)],
            [("user_id", 1), ("net_balance", -1)],
        ]
