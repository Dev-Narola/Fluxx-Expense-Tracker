"""Phone numbers in the one form Flux stores and matches them in: +91 and ten digits."""
import re
from typing import Optional

_INDIAN_MOBILE = re.compile(r"^[6-9]\d{9}$")


def normalize_indian_phone(phone: Optional[str]) -> Optional[str]:
    """'+91 98765-43210', '919876543210' and '9876543210' all become '+919876543210'.
    Anything that isn't an Indian mobile number gives None."""
    digits = re.sub(r"\D", "", phone or "")
    if len(digits) == 12 and digits.startswith("91"):
        digits = digits[2:]
    return f"+91{digits}" if _INDIAN_MOBILE.match(digits) else None


def mask_email(email: str) -> str:
    """ra***@gmail.com: enough for a friend to recognise, not enough to copy."""
    name, _, domain = email.partition("@")
    return f"{name[:2]}***@{domain}" if domain else "***"
