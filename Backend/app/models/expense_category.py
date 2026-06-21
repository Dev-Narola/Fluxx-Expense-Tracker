from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Optional, Annotated
from datetime import datetime, timezone


class ExpenseCategory(Document):
    user_id: Annotated[Optional[PydanticObjectId], Indexed()] = None
    name: str
    icon: str
    color: str
    is_default: Annotated[bool, Indexed()] = False
    monthly_budget: Optional[float] = None
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "expense_categories"
        indexes = [
            [("user_id", 1), ("name", 1)],   # fast lookup + duplicate prevention
            [("is_default", 1)],            # fast default filtering
        ]


class HiddenCategory(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    category_id: Annotated[PydanticObjectId, Indexed()]
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "hidden_categories"
        indexes = [
            [("user_id", 1), ("category_id", 1)],  # fast filtering
        ]
