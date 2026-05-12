from pydantic import BaseModel, Field
from typing import Optional


class CategoryCreate(BaseModel):
    name: str
    icon: str
    color: str
    monthly_budget: Optional[float] = None


class CategoryUpdate(BaseModel):
    name: Optional[str] = None
    icon: Optional[str] = None
    color: Optional[str] = None
    monthly_budget: Optional[float] = None


class CategoryResponse(BaseModel):
    id: str = Field(alias="_id")
    name: str
    icon: str
    color: str
    is_default: bool
    monthly_budget: Optional[float]

    class Config:
        populate_by_name = True
