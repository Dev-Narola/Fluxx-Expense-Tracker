from pydantic import BaseModel, EmailStr, Field, ConfigDict, BeforeValidator, AliasChoices
from datetime import datetime
from typing import Optional, List, Annotated, Any
from app.models.user import AuthProvider, NotificationPreferences


class UserCreate(BaseModel):
    email: EmailStr
    name: str
    phone: Optional[str] = None
    password: Optional[str] = Field(default=None, min_length=8)
    auth_provider: AuthProvider = AuthProvider.EMAIL


class UserLogin(BaseModel):
    email: EmailStr
    password: str


class UserUpdate(BaseModel):
    name: Optional[str] = None
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    biometric_enabled: Optional[bool] = None
    low_balance_threshold: Optional[float] = None


class UserPreferencesUpdate(BaseModel):
    notification_preferences: NotificationPreferences


class UserResponse(BaseModel):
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
    created_at: Optional[datetime] = None

    model_config = ConfigDict(
        populate_by_name=True,
        from_attributes=True
    )


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp: str
    new_password: str = Field(min_length=8)


class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: str = Field(min_length=8)


class DeleteAccountRequest(BaseModel):
    password: Optional[str] = None
    refresh_token: Optional[str] = None


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class PinRequest(BaseModel):
    pin: str


class GoogleTokenRequest(BaseModel):
    id_token: str
