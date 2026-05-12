from datetime import datetime, timedelta
from typing import Optional, Any, Dict
from jose import jwt, JWTError

from app.core.config import settings

def create_access_token(subject: str, custom_claims: Optional[Dict[str, Any]] = None) -> str:
    """Create a short-lived access token (e.g., 15 minutes)."""
    expire = datetime.utcnow() + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode = {"exp": expire, "sub": str(subject), "type": "access"}
    if custom_claims:
        to_encode.update(custom_claims)
    return jwt.encode(to_encode, settings.JWT_SECRET_KEY, algorithm=settings.JWT_ALGORITHM)

def create_refresh_token(subject: str, custom_claims: Optional[Dict[str, Any]] = None) -> str:
    """Create a long-lived refresh token (e.g., 30 days)."""
    expire = datetime.utcnow() + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
    to_encode = {"exp": expire, "sub": str(subject), "type": "refresh"}
    if custom_claims:
        to_encode.update(custom_claims)
    return jwt.encode(to_encode, settings.JWT_SECRET_KEY, algorithm=settings.JWT_ALGORITHM)

def decode_token(token: str) -> Optional[Dict[str, Any]]:
    """Decode and verify a JWT token."""
    try:
        payload = jwt.decode(token, settings.JWT_SECRET_KEY, algorithms=[settings.JWT_ALGORITHM])
        return payload
    except JWTError:
        return None
