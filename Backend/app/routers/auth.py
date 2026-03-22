"""Auth router — registration, login, social auth, password reset."""
from fastapi import APIRouter

router = APIRouter()


@router.post("/register")
async def register():
    """Register with email + password."""
    pass


@router.post("/verify-email")
async def verify_email():
    """Verify OTP sent to email."""
    pass


@router.post("/login")
async def login():
    """Login, returns access + refresh tokens."""
    pass


@router.post("/refresh")
async def refresh_token():
    """Exchange refresh token for new access token."""
    pass


@router.post("/logout")
async def logout():
    """Blacklist refresh token."""
    pass


@router.post("/forgot-password")
async def forgot_password():
    """Trigger OTP for password reset."""
    pass


@router.post("/reset-password")
async def reset_password():
    """Set new password with OTP."""
    pass


@router.post("/google")
async def google_auth():
    """Google OAuth login."""
    pass


@router.post("/apple")
async def apple_auth():
    """Apple Sign-in."""
    pass
