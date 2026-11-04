from fastapi import APIRouter, Depends, HTTPException, status, Request, UploadFile, File
from typing import Any, Optional
import logging
from datetime import datetime, timezone

from app.models.user import User, AuthProvider
from app.models.audit_log import AuditLog
from app.schemas.user import (
    ChangePasswordRequest, DeleteAccountRequest, GoogleTokenRequest, PinRequest, RefreshTokenRequest,
    ResetPasswordRequest, UserCreate, UserLogin, UserResponse, UserUpdate,
)
from app.services.audit_service import record_audit
from app.utils.security import get_password_hash, verify_password
from app.utils.jwt import create_access_token, create_refresh_token, decode_token
from app.utils.dependencies import get_current_user
from app.services.otp_service import OTPService
from app.core.limiter import limiter
from app.core.redis import get_redis
from fastapi import BackgroundTasks
from app.background.notification_tasks import schedule_notification

logger = logging.getLogger(__name__)
router = APIRouter()


def _token_from(body: Optional[RefreshTokenRequest], query_token: Optional[str]) -> str:
    token = (body.refresh_token if body else None) or query_token
    if not token:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail="refresh_token is required.")
    return token


def _pin_from(body: Optional[PinRequest], query_pin: Optional[str]) -> str:
    """PIN from the JSON body; the query param (which ends up in access logs)
    is kept only for app builds released before the switch."""
    pin = (body.pin if body else None) or query_pin
    if not pin:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail="pin is required.")
    return pin


@router.post("/register", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
@limiter.limit("10/minute")
async def register(request: Request, user_in: UserCreate) -> Any:
    """Register a new user with email and password."""
    user = await User.find_one(User.email == user_in.email)
    if user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="User with this email already exists."
        )

    # Hash the password
    hashed_password = None
    if user_in.password:
        hashed_password = get_password_hash(user_in.password)

    new_user = User(
        email=user_in.email,
        name=user_in.name,
        phone=user_in.phone,
        password_hash=hashed_password,
        auth_provider=user_in.auth_provider,
    )
    await new_user.insert()

    # Generate and "send" OTP
    await OTPService.generate_otp(purpose="verify_email", identifier=new_user.email)

    return new_user


@router.post("/verify-email", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def verify_email(request: Request, email: str, otp: str) -> Any:
    """Verify email via OTP."""
    user = await User.find_one(User.email == email)
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    if user.is_email_verified:
        return {"message": "Email already verified."}

    is_valid = await OTPService.verify_otp(purpose="verify_email", identifier=email, otp=otp)
    if not is_valid:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired OTP.")

    user.is_email_verified = True
    await user.save()

    # Issue tokens after verification
    access_token = create_access_token(subject=str(user.id))
    refresh_token = create_refresh_token(subject=str(user.id))

    return {
        "message": "Email successfully verified.",
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer"
    }


@router.post("/login", status_code=status.HTTP_200_OK)
@limiter.limit("10/minute")
async def login(request: Request, user_in: UserLogin, background_tasks: BackgroundTasks) -> Any:
    """Login with email and password to get JWT tokens."""
    user = await User.find_one(User.email == user_in.email)
    if not user or not user.password_hash:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid credentials.")

    if not verify_password(user_in.password, user.password_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid credentials.")

    if not user.is_email_verified:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Email not verified.")

    # Update last login
    user.last_login = datetime.now(timezone.utc)
    await user.save()

    # Issue tokens
    access_token = create_access_token(subject=str(user.id))
    refresh_token = create_refresh_token(subject=str(user.id))

    schedule_notification(
        background_tasks,
        user=user,
        type="security_login",
        title="New Login Detected",
        body=f"Your account was accessed at {datetime.now(timezone.utc).strftime('%Y-%m-%d %H:%M:%S UTC')}.",
        is_critical=True
    )

    return {
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer",
        "user": user
    }


@router.post("/refresh", status_code=status.HTTP_200_OK)
@limiter.limit("10/minute")
async def refresh_token(
    request: Request,
    body: Optional[RefreshTokenRequest] = None,
    refresh_token: Optional[str] = None,
) -> Any:
    """Refresh access token. Token goes in the JSON body; the query param is
    kept only for app builds released before the switch."""
    refresh_token = _token_from(body, refresh_token)
    redis = await get_redis()
    
    is_blacklisted = await redis.get(f"blacklist:{refresh_token}")
    if is_blacklisted:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Token revoked.")

    payload = decode_token(refresh_token)
    if not payload or payload.get("type") != "refresh":
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid token.")

    user_id = payload.get("sub")
    user = await User.get(user_id)
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    import time
    expires_in = payload.get("exp", 0) - int(time.time())
    if expires_in > 0:
        await redis.setex(f"blacklist:{refresh_token}", expires_in, "true")

    new_access_token = create_access_token(subject=str(user.id))
    new_refresh_token = create_refresh_token(subject=str(user.id))

    return {
        "access_token": new_access_token,
        "refresh_token": new_refresh_token,
        "token_type": "bearer"
    }


@router.post("/logout", status_code=status.HTTP_200_OK)
async def logout(
    body: Optional[RefreshTokenRequest] = None,
    refresh_token: Optional[str] = None,
) -> Any:
    """Logout by blacklisting the refresh token."""
    refresh_token = _token_from(body, refresh_token)
    redis = await get_redis()
    payload = decode_token(refresh_token)
    if payload:
        import time
        expires_in = payload.get("exp", 0) - int(time.time())
        if expires_in > 0:
            await redis.setex(f"blacklist:{refresh_token}", expires_in, "true")
    
    return {"message": "Successfully logged out."}


@router.post("/forgot-password", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def forgot_password(request: Request, email: str) -> Any:
    """Trigger OTP for password reset."""
    user = await User.find_one(User.email == email)
    if user:
        await OTPService.generate_otp(purpose="reset_password", identifier=email)
    return {"message": "If the email is registered, an OTP has been sent."}


@router.post("/resend-otp", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def resend_otp(request: Request, email: str) -> Any:
    """Resend email verification OTP."""
    user = await User.find_one(User.email == email)
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    if user.is_email_verified:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already verified.")

    await OTPService.generate_otp(purpose="verify_email", identifier=email)
    return {"message": "OTP resent successfully."}


@router.post("/reset-password", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def reset_password(request: Request, body: ResetPasswordRequest, background_tasks: BackgroundTasks) -> Any:
    """Reset password using OTP. Body (not query) so the password never lands in access logs."""
    user = await User.find_one(User.email == body.email)
    if not user:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired OTP.")

    is_valid = await OTPService.verify_otp(purpose="reset_password", identifier=body.email, otp=body.otp)
    if not is_valid:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired OTP.")

    user.password_hash = get_password_hash(body.new_password)
    await user.save()
    await record_audit(request, user.id, "password.reset")

    schedule_notification(
        background_tasks,
        user=user,
        type="security_password_changed",
        title="Password Changed",
        body="Your account password was recently updated.",
        is_critical=True
    )
    
    return {"message": "Password updated successfully."}


@router.post("/setup-pin", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def setup_pin(
    request: Request,
    background_tasks: BackgroundTasks,
    body: Optional[PinRequest] = None,
    pin: Optional[str] = None,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Set or update the transaction PIN."""
    pin = _pin_from(body, pin)
    if len(pin) not in (4, 6) or not pin.isdigit():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="PIN must be 4 or 6 digits.")

    first_time = current_user.pin_hash is None
    current_user.pin_hash = get_password_hash(pin)
    await current_user.save()
    await record_audit(request, current_user.id, "pin.set", first_time=first_time)

    schedule_notification(
        background_tasks,
        user=current_user,
        type="security_pin_changed",
        title="PIN Setup Complete",
        body="Your transaction PIN has been successfully setup or changed.",
        is_critical=True
    )
    
    return {"message": "PIN setup successfully."}


@router.post("/verify-pin", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def verify_pin(
    request: Request,
    body: Optional[PinRequest] = None,
    pin: Optional[str] = None,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Verify the transaction PIN."""
    pin = _pin_from(body, pin)
    if not current_user.pin_hash:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="PIN not setup.")
        
    if not verify_password(pin, current_user.pin_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid PIN.")
        
    return {"message": "PIN verified successfully."}


@router.post("/google/token", status_code=status.HTTP_200_OK)
@limiter.limit("10/minute")
async def google_token_auth(
    request: Request,
    body: Optional[GoogleTokenRequest] = None,
    id_token: Optional[str] = None,
) -> Any:
    """Authenticate via Google ID token from the mobile app. The token goes in
    the JSON body; the query param is kept only for older app builds."""
    id_token = (body.id_token if body else None) or id_token
    if not id_token:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail="id_token is required.")
    from google.oauth2 import id_token as google_id_token
    from google.auth.transport import requests as google_requests
    from app.core.config import settings

    try:
        idinfo = google_id_token.verify_oauth2_token(
            id_token,
            google_requests.Request(),
            settings.GOOGLE_CLIENT_ID,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid Google token: {e}",
        )

    email = idinfo.get("email")
    name = idinfo.get("name", "")
    if not email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Google token missing email claim.",
        )

    user = await User.find_one(User.email == email)
    is_new = False
    
    if not user:
        user = User(
            email=email,
            name=name,
            auth_provider=AuthProvider.GOOGLE,
            is_email_verified=True,
        )
        await user.insert()
        is_new = True

    user.last_login = datetime.now(timezone.utc)
    await user.save()

    access_token = create_access_token(subject=str(user.id))
    refresh_token = create_refresh_token(subject=str(user.id))

    return {
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer",
        "user": user,
        "is_new_user": is_new,
    }


@router.get("/me", response_model=UserResponse)
async def get_me(current_user: User = Depends(get_current_user)) -> Any:
    """Get current user profile."""
    return current_user


@router.put("/update-profile", response_model=UserResponse)
async def update_profile(
    request: Request,
    user_update: UserUpdate,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Update user profile information."""
    if user_update.name is not None:
        current_user.name = user_update.name
    if user_update.phone is not None:
        current_user.phone = user_update.phone
    if user_update.avatar_url is not None:
        current_user.avatar_url = user_update.avatar_url
    if user_update.biometric_enabled is not None:
        current_user.biometric_enabled = user_update.biometric_enabled
    if user_update.low_balance_threshold is not None:
        current_user.low_balance_threshold = user_update.low_balance_threshold

    await current_user.save()
    # Field names only: the values (name, phone) are personal data.
    changed = sorted(user_update.model_dump(exclude_none=True))
    if changed:
        await record_audit(request, current_user.id, "profile.update", fields=changed)
    return current_user


@router.post("/upload-avatar", response_model=UserResponse)
async def upload_avatar(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
) -> Any:
    """
    Upload a new profile avatar.

    Avatars are stored on Cloudinary (durable CDN) instead of the local
    filesystem — Render's disk is ephemeral, so the previous ``uploads/avatars``
    path lost images on every restart.

    A 30-day ``eager`` transformation is applied via Cloudinary's URL API,
    so the mobile app gets an already-optimised image and we don't pay
    for hot-transformations on each request.
    """
    from app.services.cloudinary_service import CloudinaryService

    if not file.content_type or not file.content_type.startswith("image/"):
        raise HTTPException(
            status_code=400,
            detail="Avatar must be an image (jpeg, png, webp).",
        )

    try:
        result = await CloudinaryService.upload_avatar(
            file=file, user_id=str(current_user.id)
        )
    except HTTPException:
        raise
    except Exception as exc:  # pragma: no cover — defensive
        logger.exception("Avatar upload failed: %s", exc)
        raise HTTPException(
            status_code=502, detail="Avatar upload failed."
        ) from exc

    secure_url: str = result.get("secure_url", "")
    current_user.avatar_url = secure_url
    await current_user.save()
    return current_user


@router.post("/change-password", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def change_password(
    request: Request,
    body: ChangePasswordRequest,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Change password for email accounts (requires the current password)."""
    if not current_user.password_hash or not verify_password(
        body.current_password, current_user.password_hash
    ):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Current password is incorrect.")

    current_user.password_hash = get_password_hash(body.new_password)
    current_user.updated_at = datetime.now(timezone.utc)
    await current_user.save()
    await record_audit(request, current_user.id, "password.change")

    schedule_notification(
        background_tasks,
        user=current_user,
        type="security_password_changed",
        title="Password Changed",
        body="Your account password was recently updated.",
        is_critical=True,
    )
    return {"message": "Password updated successfully."}


@router.delete("/account", status_code=status.HTTP_200_OK)
@limiter.limit("3/minute")
async def delete_account(
    request: Request,
    body: DeleteAccountRequest,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Permanently delete the user and every document they own.

    Email accounts must re-enter their password; Google accounts are already
    re-authenticated by the bearer token.
    """
    if current_user.password_hash and not verify_password(
        body.password or "", current_user.password_hash
    ):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Password is incorrect.")

    from app.models import (
        Contact, Expense, ExpenseCategory, HiddenCategory, IncomeEntry,
        LedgerEntry, Subscription, Wallet, WalletTransaction,
    )
    from app.models.device_token import DeviceToken
    from app.models.notification import Notification
    from app.services.cloudinary_service import CloudinaryService

    uid = current_user.id
    for model in (
        WalletTransaction, Expense, IncomeEntry, Subscription, LedgerEntry,
        Contact, HiddenCategory, ExpenseCategory, Wallet,
    ):
        await model.find({"user_id": uid}).delete()
    for model in (DeviceToken, Notification, AuditLog):
        await model.find({"user_id": str(uid)}).delete()
    await CloudinaryService.delete_user_media(str(uid))

    if body.refresh_token:
        payload = decode_token(body.refresh_token)
        if payload:
            import time
            expires_in = payload.get("exp", 0) - int(time.time())
            if expires_in > 0:
                redis = await get_redis()
                await redis.setex(f"blacklist:{body.refresh_token}", expires_in, "true")

    await current_user.delete()
    # The user's earlier audit entries went with the rest of their data;
    # this one record of the deletion itself is kept (and expires in a year).
    await record_audit(request, uid, "account.delete")
    logger.info("Account %s deleted by user request.", uid)
    return {"message": "Account and all data deleted."}


@router.get("/export-data", status_code=status.HTTP_200_OK)
@limiter.limit("3/minute")
async def export_all_data(request: Request, current_user: User = Depends(get_current_user)) -> Any:
    """Full machine-readable copy of everything stored for this user (PRD 4.9.3)."""
    from app.models import (
        Contact, Expense, ExpenseCategory, IncomeEntry, LedgerEntry,
        Subscription, Wallet, WalletTransaction,
    )
    from app.models.notification import Notification

    uid = current_user.id

    async def dump(model, key=uid):
        return [d.model_dump(mode="json") for d in await model.find({"user_id": key}).to_list()]

    return {
        "exported_at": datetime.now(timezone.utc).isoformat(),
        "profile": current_user.model_dump(
            mode="json", exclude={"password_hash", "pin_hash", "fcm_tokens"}
        ),
        "wallets": await dump(Wallet),
        "wallet_transactions": await dump(WalletTransaction),
        "expenses": await dump(Expense),
        "income": await dump(IncomeEntry),
        "custom_categories": await dump(ExpenseCategory),
        "subscriptions": await dump(Subscription),
        "contacts": await dump(Contact),
        "ledger_entries": await dump(LedgerEntry),
        "notifications": await dump(Notification, str(uid)),
    }
