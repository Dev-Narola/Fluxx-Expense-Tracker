"""Phone numbers in the one form Flux stores and matches them in: E.164 ("+" country code number).

People type numbers without the country code for their own country, so that comes from the
user's country. Indian mobiles are checked strictly because they're the most common here.
"""
import re
from typing import Optional

_INDIAN_MOBILE = re.compile(r"^[6-9]\d{9}$")

# ISO 3166-1 alpha-2 -> international calling code, for numbers typed without one.
CALLING_CODES = {
    "IN": "91", "US": "1", "CA": "1", "GB": "44", "IE": "353", "AU": "61", "NZ": "64", "SG": "65",
    "MY": "60", "ID": "62", "PH": "63", "TH": "66", "VN": "84", "JP": "81", "KR": "82", "CN": "86",
    "HK": "852", "TW": "886", "AE": "971", "SA": "966", "QA": "974", "KW": "965", "BH": "973",
    "OM": "968", "PK": "92", "BD": "880", "LK": "94", "NP": "977", "BT": "975", "MV": "960",
    "DE": "49", "FR": "33", "ES": "34", "IT": "39", "NL": "31", "BE": "32", "PT": "351", "AT": "43",
    "CH": "41", "SE": "46", "NO": "47", "DK": "45", "FI": "358", "PL": "48", "CZ": "420", "GR": "30",
    "RO": "40", "HU": "36", "TR": "90", "RU": "7", "UA": "380", "IL": "972", "EG": "20", "ZA": "27",
    "NG": "234", "KE": "254", "GH": "233", "TZ": "255", "UG": "256", "BR": "55", "MX": "52",
    "AR": "54", "CL": "56", "CO": "57", "PE": "51",
}


def calling_code(country: Optional[str]) -> str:
    return CALLING_CODES.get((country or "IN").upper(), "91")


def normalize_phone(phone: Optional[str], country: Optional[str] = "IN") -> Optional[str]:
    """'+91 98765-43210', '919876543210' and (for an Indian user) '9876543210' all become
    '+919876543210'; '(415) 555-0100' for a US user becomes '+14155550100'.
    Anything that can't be a phone number gives None."""
    raw = (phone or "").strip()
    digits = re.sub(r"\D", "", raw)
    if not digits:
        return None
    if raw.startswith("+"):
        pass
    elif digits.startswith("00"):
        digits = digits[2:]  # 0044 7911 123456: the international prefix used in Europe
    else:
        code = calling_code(country)
        national = digits.lstrip("0")  # trunk prefix: 07911 123456 (UK), 0412 345 678 (AU)
        if code == "91" and len(digits) == 12 and digits.startswith("91"):
            pass  # an Indian number with 91 but no +
        elif code == "1" and len(digits) == 11 and digits.startswith("1"):
            pass
        else:
            digits = code + national
    if digits.startswith("91"):  # India; no other country code starts with 91
        return f"+{digits}" if _INDIAN_MOBILE.match(digits[2:]) else None
    return f"+{digits}" if 8 <= len(digits) <= 15 else None


def normalize_indian_phone(phone: Optional[str]) -> Optional[str]:
    """A number typed in India: the same as ``normalize_phone(phone, "IN")``."""
    return normalize_phone(phone, "IN")


def mask_email(email: str) -> str:
    """ra***@gmail.com: enough for a friend to recognise, not enough to copy."""
    name, _, domain = email.partition("@")
    return f"{name[:2]}***@{domain}" if domain else "***"
