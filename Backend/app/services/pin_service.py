"""PIN checks and lockout (PRD 4.1.5).

Every 5 wrong PINs starts a 30-second cooldown. After 3 such rounds the PIN locks
until it is reset with a code sent by email. State lives on the user, so it survives
app restarts and can't be cleared by reinstalling the app.
"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

from fastapi import HTTPException, Request, status

from app.models.user import User
from app.services.audit_service import record_audit
from app.utils.dates import as_utc
from app.utils.security import get_password_hash, verify_password

ATTEMPTS_PER_ROUND = 5
COOLDOWN_SECONDS = 30
MAX_ROUNDS = 3

_LOCKED_MESSAGE = "PIN locked after too many wrong attempts. Reset it with the code sent to your email."


def validate_pin_format(pin: str) -> None:
    if len(pin) not in (4, 6) or not pin.isdigit():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="PIN must be 4 or 6 digits.")


async def check_pin(request: Request, user: User, pin: str) -> None:
    """Returns if the PIN is right. Otherwise raises 401, 429 (cooldown) or 423 (locked)."""
    if user.pin_hash is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Set up a PIN first.")
    if user.pin_locked:
        raise HTTPException(status_code=status.HTTP_423_LOCKED, detail=_LOCKED_MESSAGE)

    now = datetime.now(timezone.utc)
    if user.pin_cooldown_until and as_utc(user.pin_cooldown_until) > now:
        seconds = int((as_utc(user.pin_cooldown_until) - now).total_seconds()) + 1
        raise _cooldown_error(seconds)

    if verify_password(pin, user.pin_hash):
        if user.pin_failed_attempts or user.pin_cooldown_until:
            user.pin_failed_attempts = 0
            user.pin_cooldown_until = None
            await user.save()
        return

    user.pin_failed_attempts += 1
    if user.pin_failed_attempts >= ATTEMPTS_PER_ROUND * MAX_ROUNDS:
        user.pin_locked = True
        await user.save()
        await record_audit(request, user.id, "pin.locked")
        raise HTTPException(status_code=status.HTTP_423_LOCKED, detail=_LOCKED_MESSAGE)

    if user.pin_failed_attempts % ATTEMPTS_PER_ROUND == 0:
        user.pin_cooldown_until = now + timedelta(seconds=COOLDOWN_SECONDS)
        await user.save()
        raise _cooldown_error(COOLDOWN_SECONDS)

    await user.save()
    left = ATTEMPTS_PER_ROUND - user.pin_failed_attempts % ATTEMPTS_PER_ROUND
    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail=f"Invalid PIN. {left} attempt(s) left before a short wait.",
    )


def _cooldown_error(seconds: int) -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_429_TOO_MANY_REQUESTS,
        detail=f"Too many wrong PINs. Try again in {seconds} seconds.",
        headers={"Retry-After": str(seconds)},
    )


def set_pin(user: User, pin: str) -> None:
    """Store a new PIN and clear any lockout. The caller saves the user."""
    user.pin_hash = get_password_hash(pin)
    user.pin_failed_attempts = 0
    user.pin_cooldown_until = None
    user.pin_locked = False
