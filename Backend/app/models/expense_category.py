"""Expense Category document model."""
from beanie import Document, Indexed, PydanticObjectId
from pydantic import Field
from typing import Optional
from datetime import datetime


class ExpenseCategory(Document):
    user_id: Optional[Indexed(PydanticObjectId)] = None
    name: str
    icon: str
    color: str
    is_default: bool = False
    monthly_budget: Optional[float] = None
    created_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "expense_categories"
        indexes = [
            [("user_id", 1)],
            [("is_default", 1)],
            [("user_id", 1), ("is_default", 1)],
        ]
