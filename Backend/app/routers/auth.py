import logging
import time
from datetime import datetime, timezone
from typing import Any, Optional

from fastapi import APIRouter, BackgroundTasks, Depends, File, HTTPException, Request, UploadFile, status
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token

from app.background.notification_tasks import schedule_notification, send_notification_safely
from app.core.config import settings
from app.models import (
    AuditLog, Contact, DeviceToken, Expense, ExpenseCategory, HiddenCategory, IncomeEntry,
    LedgerEntry, Notification, Subscription, Wallet, WalletTransaction,
)
from app.models.user import AuthProvider, User
from app.schemas.user import (
    ChangePasswordRequest, DeleteAccountRequest, EmailRequest, GoogleTokenRequest, PinRequest,
    RefreshTokenRequest, ResetPasswordRequest, ResetPinRequest, SetPinRequest, UserCreate,
    UserLogin, UserResponse, UserUpdate, VerifyEmailRequest,
)
from app.services import ledger_service
from app.services.audit_service import record_audit
from app.services.cloudinary_service import CloudinaryService
from app.services.pin_service import check_pin, set_pin, validate_pin_format
from app.utils.security import get_password_hash, verify_password
from app.utils.jwt import create_access_token, create_refresh_token, decode_token
from app.utils.dependencies import get_current_user
import pytz

from app.routers.legal import POLICY_VERSION
from app.utils.phone import normalize_phone
from app.services.otp_service import OTPService
from app.core.limiter import limiter
from app.core.redis import get_redis

logger = logging.getLogger(__name__)
router = APIRouter()


_PASSWORD_HISTORY_SIZE = 3


async def _blacklist(refresh_token: str) -> None:
    """Revoke a refresh token until it would have expired anyway."""
    payload = decode_token(refresh_token)
    if not payload:
        return
    expires_in = payload.get("exp", 0) - int(time.time())
    if expires_in > 0:
        redis = await get_redis()
        await redis.setex(f"blacklist:{refresh_token}", expires_in, "true")


def _set_new_password(user: User, new_password: str) -> None:
    """PRD 4.1.6: a new password must differ from the last 3. The caller saves the user."""
    known = [h for h in [user.password_hash, *user.password_history] if h]
    if any(verify_password(new_password, old) for old in known):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="New password must be different from your last 3 passwords.",
        )
    user.password_history = known[:_PASSWORD_HISTORY_SIZE]
    user.password_hash = get_password_hash(new_password)


def _clean_phone(phone: Optional[str], country: Optional[str] = "IN") -> Optional[str]:
    """Stored as E.164 (+919876543210) so borrow/lend contacts can find the account."""
    if phone is None:
        return None
    return normalize_phone(phone, country) or phone.strip() or None


def _apply_locale(user: User, country: Optional[str], currency: Optional[str], tz: Optional[str]) -> None:
    """Country and currency from the phone's settings; an unknown time zone is ignored."""
    if country:
        user.country = country
    if currency:
        user.currency = currency
    if tz and tz in pytz.all_timezones_set:
        user.notification_preferences.timezone = tz


def _record_consent(user: User, accepted: Optional[bool]) -> None:
    if accepted:
        user.terms_accepted_at = datetime.now(timezone.utc)
        user.terms_version = POLICY_VERSION


async def _offer_shared_ledgers(user: User) -> None:
    """People who saved this number as a borrow/lend contact can now link with this account."""
    for contact in await ledger_service.contacts_saved_with(user):
        owner = await User.get(contact.user_id)
        if owner:
            await send_notification_safely(
                owner, type="ledger_match", title=f"{contact.name} uses Flux",
                body=f"Link your borrow & lend with {contact.name} so you both see the same entries.",
                payload={"contact_id": str(contact.id)},
            )


@router.post("/register", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
@limiter.limit("10/minute")
async def register(request: Request, user_in: UserCreate, background_tasks: BackgroundTasks) -> Any:
    """Register a new user with email and password."""
    user = await User.find_one(User.email == user_in.email)
    if user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="User with this email already exists."
        )

    new_user = User(
        email=user_in.email,
        name=user_in.name,
        phone=_clean_phone(user_in.phone, user_in.country or "IN"),
        password_hash=get_password_hash(user_in.password),
    )
    _apply_locale(new_user, user_in.country, user_in.currency, user_in.timezone)
    _record_consent(new_user, user_in.accepted_terms)
    await new_user.insert()
    background_tasks.add_task(_offer_shared_ledgers, new_user)

    try:
        await OTPService.generate_otp(purpose="verify_email", identifier=new_user.email)
    except HTTPException:
        # The account exists now, so an error here would trap them: signing up again
        # says "already exists". The code screen's Resend button tries the email again.
        pass

    return new_user


@router.post("/verify-email", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def verify_email(request: Request, body: VerifyEmailRequest) -> Any:
    """Verify email via OTP."""
    email, otp = body.email, body.otp
    user = await User.find_one(User.email == email)
    if not user:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired OTP.")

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
        "user": UserResponse.model_validate(user),
    }


@router.post("/refresh", status_code=status.HTTP_200_OK)
@limiter.limit("10/minute")
async def refresh_token(request: Request, body: RefreshTokenRequest) -> Any:
    """Swap a refresh token for a new pair. The old one is revoked (rotation)."""
    redis = await get_redis()
    if await redis.get(f"blacklist:{body.refresh_token}"):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Token revoked.")

    payload = decode_token(body.refresh_token)
    if not payload or payload.get("type") != "refresh":
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid token.")

    user = await User.get(payload.get("sub"))
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    await _blacklist(body.refresh_token)
    return {
        "access_token": create_access_token(subject=str(user.id)),
        "refresh_token": create_refresh_token(subject=str(user.id)),
        "token_type": "bearer",
    }


@router.post("/logout", status_code=status.HTTP_200_OK)
async def logout(body: RefreshTokenRequest) -> Any:
    """Logout by revoking the refresh token."""
    await _blacklist(body.refresh_token)
    return {"message": "Successfully logged out."}


@router.post("/forgot-password", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def forgot_password(request: Request, body: EmailRequest) -> Any:
    """Send a password-reset OTP. The reply is the same whether or not the email exists."""
    if await User.find_one(User.email == body.email):
        await OTPService.generate_otp(purpose="reset_password", identifier=body.email)
    return {"message": "If the email is registered, an OTP has been sent."}


@router.post("/resend-otp", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def resend_otp(request: Request, body: EmailRequest) -> Any:
    """Resend the email-verification OTP. Same reply either way, so emails can't be probed."""
    user = await User.find_one(User.email == body.email)
    if user and not user.is_email_verified:
        await OTPService.generate_otp(purpose="verify_email", identifier=body.email)
    return {"message": "If the email needs verifying, an OTP has been sent."}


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

    _set_new_password(user, body.new_password)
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


def _notify_pin_changed(background_tasks: BackgroundTasks, user: User) -> None:
    schedule_notification(
        background_tasks,
        user=user,
        type="security_pin_changed",
        title="PIN updated",
        body="Your Flux PIN was set or changed. If this wasn't you, reset it now.",
        is_critical=True,
    )


@router.post("/setup-pin", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def setup_pin(
    request: Request,
    body: SetPinRequest,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Set the first PIN, or change it. Changing needs the current PIN."""
    validate_pin_format(body.pin)
    first_time = current_user.pin_hash is None
    if not first_time:
        if not body.current_pin:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail="current_pin is required."
            )
        await check_pin(request, current_user, body.current_pin)

    set_pin(current_user, body.pin)
    await current_user.save()
    await record_audit(request, current_user.id, "pin.set", first_time=first_time)
    _notify_pin_changed(background_tasks, current_user)
    return {"message": "PIN setup successfully."}


@router.post("/verify-pin", status_code=status.HTTP_200_OK)
@limiter.limit("30/minute")
async def verify_pin(
    request: Request,
    body: PinRequest,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Check the PIN. Wrong tries count towards the cooldown and lockout (see pin_service)."""
    await check_pin(request, current_user, body.pin)
    return {"message": "PIN verified successfully."}


@router.post("/forgot-pin", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def forgot_pin(request: Request, current_user: User = Depends(get_current_user)) -> Any:
    """Email a code for resetting the PIN. This is also how a locked PIN gets unlocked."""
    await OTPService.generate_otp(purpose="reset_pin", identifier=current_user.email)
    return {"message": "A code has been sent to your email."}


@router.post("/reset-pin", status_code=status.HTTP_200_OK)
@limiter.limit("5/minute")
async def reset_pin(
    request: Request,
    body: ResetPinRequest,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Set a new PIN using the emailed code, clearing any lockout."""
    validate_pin_format(body.pin)
    if not await OTPService.verify_otp("reset_pin", current_user.email, body.otp):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired code.")

    set_pin(current_user, body.pin)
    await current_user.save()
    await record_audit(request, current_user.id, "pin.reset")
    _notify_pin_changed(background_tasks, current_user)
    return {"message": "PIN reset successfully."}


@router.post("/google/token", status_code=status.HTTP_200_OK)
@limiter.limit("10/minute")
async def google_token_auth(request: Request, body: GoogleTokenRequest) -> Any:
    """Sign in with a Google ID token from the mobile app."""
    try:
        idinfo = google_id_token.verify_oauth2_token(
            body.id_token,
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
        _apply_locale(user, body.country, body.currency, body.timezone)
        _record_consent(user, body.accepted_terms)
        await user.insert()
        is_new = True
    elif not user.is_email_verified:
        # Someone registered this email without proving they own it. Google just proved
        # who really does, so drop that password or its setter keeps a way in.
        user.password_hash = None
        user.is_email_verified = True

    user.last_login = datetime.now(timezone.utc)
    await user.save()

    access_token = create_access_token(subject=str(user.id))
    refresh_token = create_refresh_token(subject=str(user.id))

    return {
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer",
        "user": UserResponse.model_validate(user),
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
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> Any:
    """Update user profile information."""
    if user_update.name is not None:
        current_user.name = user_update.name
    if user_update.timezone is not None and user_update.timezone not in pytz.all_timezones_set:
        raise HTTPException(status_code=422, detail="Unknown time zone.")
    _apply_locale(current_user, user_update.country, user_update.currency, user_update.timezone)
    phone_changed = False
    if user_update.phone is not None:
        phone = _clean_phone(user_update.phone, current_user.country)
        phone_changed = phone != current_user.phone
        current_user.phone = phone
    if user_update.avatar_url is not None:
        current_user.avatar_url = user_update.avatar_url
    if user_update.biometric_enabled is not None:
        current_user.biometric_enabled = user_update.biometric_enabled
    if user_update.low_balance_threshold is not None:
        current_user.low_balance_threshold = user_update.low_balance_threshold

    await current_user.save()
    if phone_changed:
        background_tasks.add_task(_offer_shared_ledgers, current_user)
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

    _set_new_password(current_user, body.new_password)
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

    uid = current_user.id
    # Friends who shared a ledger keep their entries, unlinked.
    friend_contacts = [c.id for c in await Contact.find({"linked_user_id": uid}).to_list()]
    if friend_contacts:
        await LedgerEntry.find({"contact_id": {"$in": friend_contacts}}).update({"$set": {"link_id": None}})
        await Contact.find({"_id": {"$in": friend_contacts}}).update({"$set": {"linked_user_id": None}})
    for model in (
        WalletTransaction, Expense, IncomeEntry, Subscription, LedgerEntry,
        Contact, HiddenCategory, ExpenseCategory, Wallet,
    ):
        await model.find({"user_id": uid}).delete()
    for model in (DeviceToken, Notification, AuditLog):
        await model.find({"user_id": str(uid)}).delete()
    await CloudinaryService.delete_user_media(str(uid))

    if body.refresh_token:
        await _blacklist(body.refresh_token)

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
    uid = current_user.id

    async def dump(model, key=uid):
        return [d.model_dump(mode="json") for d in await model.find({"user_id": key}).to_list()]

    return {
        "exported_at": datetime.now(timezone.utc).isoformat(),
        "profile": current_user.model_dump(
            mode="json",
            exclude={
                "password_hash", "pin_hash", "password_history", "pin_failed_attempts",
                "pin_cooldown_until", "pin_locked",
            },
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
