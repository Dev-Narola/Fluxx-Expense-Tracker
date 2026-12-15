import re
from datetime import datetime
from typing import Annotated, Optional

from pydantic import (
    AfterValidator, AliasChoices, BaseModel, BeforeValidator, ConfigDict, EmailStr, Field,
)

from app.models.user import AuthProvider, NotificationPreferences


def _check_password(value: str) -> str:
    """PRD 4.1.1: 8+ characters, at least one number and one special character."""
    if len(value) < 8:
        raise ValueError("Password must be at least 8 characters")
    if not re.search(r"\d", value):
        raise ValueError("Password must contain a number")
    if not re.search(r"[^A-Za-z0-9]", value):
        raise ValueError("Password must contain a special character")
    return value


StrongPassword = Annotated[str, AfterValidator(_check_password)]


_COUNTRY = r"^[A-Z]{2}$"  # ISO 3166-1 alpha-2
_CURRENCY = r"^[A-Z]{3}$"  # ISO 4217


class UserCreate(BaseModel):
    email: EmailStr
    name: str = Field(min_length=1, max_length=100)
    phone: Optional[str] = None
    password: StrongPassword
    country: Optional[str] = Field(default=None, pattern=_COUNTRY)
    currency: Optional[str] = Field(default=None, pattern=_CURRENCY)
    timezone: Optional[str] = Field(default=None, max_length=64)
    accepted_terms: Optional[bool] = None  # the sign-up checkbox (DPDP, GDPR consent)


class UserLogin(BaseModel):
    email: EmailStr
    password: str


class UserUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=1, max_length=100)
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    biometric_enabled: Optional[bool] = None
    low_balance_threshold: Optional[float] = Field(default=None, ge=0)
    country: Optional[str] = Field(default=None, pattern=_COUNTRY)
    currency: Optional[str] = Field(default=None, pattern=_CURRENCY)
    timezone: Optional[str] = Field(default=None, max_length=64)


class UserResponse(BaseModel):
    """The only user fields clients may see: never hashes or lockout counters."""

    id: Annotated[str, BeforeValidator(str)] = Field(validation_alias=AliasChoices("id", "_id"))
    email: EmailStr
    name: str
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    auth_provider: AuthProvider
    is_email_verified: bool
    biometric_enabled: bool
    low_balance_threshold: float
    notification_preferences: NotificationPreferences
    is_active: bool
    has_pin: bool
    pin_locked: bool
    country: str = "IN"
    currency: str = "INR"
    terms_accepted_at: Optional[datetime] = None
    created_at: Optional[datetime] = None

    model_config = ConfigDict(populate_by_name=True, from_attributes=True)


class EmailRequest(BaseModel):
    email: EmailStr


class VerifyEmailRequest(BaseModel):
    email: EmailStr
    otp: str


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp: str
    new_password: StrongPassword


class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: StrongPassword


class DeleteAccountRequest(BaseModel):
    password: Optional[str] = None
    refresh_token: Optional[str] = None


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class PinRequest(BaseModel):
    pin: str


class SetPinRequest(BaseModel):
    pin: str
    current_pin: Optional[str] = None  # required when a PIN is already set


class ResetPinRequest(BaseModel):
    otp: str
    pin: str


class GoogleTokenRequest(BaseModel):
    id_token: str
    # Used only when this sign-in creates the account.
    country: Optional[str] = Field(default=None, pattern=_COUNTRY)
    currency: Optional[str] = Field(default=None, pattern=_CURRENCY)
    timezone: Optional[str] = Field(default=None, max_length=64)
    accepted_terms: Optional[bool] = None
