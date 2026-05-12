from pydantic import BaseModel, Field
from typing import Optional


class ContactCreate(BaseModel):
    name: str
    phone: str
    photo_url: Optional[str] = None


class ContactUpdate(BaseModel):
    name: Optional[str] = None
    phone: Optional[str] = None
    photo_url: Optional[str] = None


class ContactResponse(BaseModel):
    id: str = Field(alias="_id")
    name: str
    phone: str
    photo_url: Optional[str]
    net_balance: float

    class Config:
        populate_by_name = True
