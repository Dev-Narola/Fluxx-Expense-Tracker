"""Reads a bank or wallet SMS and works out whether it records a transaction.

Runs on the server so bank formats can be fixed without shipping a new app. The
message text is never stored or logged: only the fields returned here are kept,
and only once the user chooses to add the transaction.
"""
from __future__ import annotations

import hashlib
import re
from dataclasses import asdict, dataclass
from datetime import datetime, timedelta
from typing import Any, Dict, Optional

# Banks send from alphanumeric IDs like VM-HDFCBK or HDFCBK. A phone number is a
# person, and anyone could text "Rs 500 debited" from one.
_BUSINESS_SENDER = re.compile(r"^(?:[A-Z0-9]{2}-)?(?=[A-Z0-9-]*[A-Z])[A-Z0-9]{3,9}(?:-[A-Z])?$")
# Outside India banks often text from short codes (US 5-6 digits, UK 5 digits). A person's
# number is never this short.
_SHORT_CODE = re.compile(r"^\d{3,6}$")

_OTP = re.compile(r"\b(otp|one[- ]time password|verification code|passcode|cvv)\b", re.I)
_NOT_DONE = re.compile(
    r"\b(failed|declined|unsuccessful|was not|could not|will be (?:debited|charged|deducted)"
    r"|scheduled|requested|request for|has requested|due (?:on|date|by)|min(?:imum)?\.? (?:amt|amount)?\s*due"
    r"|total (?:amt |amount )?due|statement (?:is )?generated|bill (?:is )?generated)\b",
    re.I,
)
_PROMO = re.compile(
    r"\b(pre-?approved|eligible|apply now|offers?|get up ?to|congratulations|win\b|free|click|limit increased"
    r"|on your next|off on|voucher|coupon|shop now|hurry|flat|discount)\b",
    re.I,
)
# Words only a finished payment uses. "Cashback" and "purchase" also appear in adverts.
_COMPLETED = re.compile(
    r"\b(debited|credited|spent|withdrawn|received|deducted|sent|paid|refunded|charged|made a)\b", re.I
)
_DEBIT = re.compile(
    r"\b(debited|debit|spent|paid|sent|withdrawn|withdrawal|purchase[d]?|charged|deducted|payment of|transferred to|made a)\b",
    re.I,
)
_CREDIT = re.compile(
    r"\b(credited|credit of|received|deposited|refund(?:ed)?|cashback|reversed|reversal)\b", re.I
)
_AMOUNT = re.compile(
    r"(?<![A-Za-z])(?:INR|Rs\.?|₹|USD|US\$|EUR|€|GBP|£|AED|SAR|QAR|OMR|KWD|BHD|SGD|S\$|AUD|A\$|CAD|C\$"
    r"|NZD|MYR|RM|PHP|₱|NPR|LKR|BDT|৳|PKR|KES|NGN|₦|ZAR|JPY|¥|\$)\s*([\d,]+(?:\.\d{1,2})?)",
    re.I,
)
# Amounts right after these words are a balance or limit, not the transaction.
_NOT_THE_AMOUNT = re.compile(
    r"(?:bal(?:ance)?|limit|avl|avail(?:able)?|outstanding|o/s)[^\d]{0,15}$", re.I
)
_ACCOUNT = re.compile(
    r"\b(?:a/?c|acct|account|card)\b(?:\s*(?:no\.?|number|ending|ending in|ending with|in|with))*[\s:]*[xX*.\-\s]*(\d{3,})",
    re.I,
)
_REFERENCE = re.compile(
    r"\b(?:ref(?:erence)?(?:\s*no\.?|\s*id)?|txn\s*(?:id|no\.?)|utr|rrn)[\s:#.\-]*([A-Za-z0-9]{6,})", re.I
)
_VPA = re.compile(r"\b([a-z0-9._\-]+)@[a-z0-9.\-]+\b", re.I)
_UPI_PATH = re.compile(r"\bUPI[/:\-][A-Z0-9]+[/:\-]\d+[/:\-]([A-Za-z0-9 &._]+)", re.I)
_MERCHANT_END = r"(?=\s+(?:on|via|using|with|ref|upi|avl|avail|bal|balance|txn|dated|not you|if|from|by)\b|[.,;:(]|\s*$)"
_NAME = r"([A-Z0-9][A-Za-z0-9&._'\- ]{1,40}?)"
# Money goes "to" a merchant and comes "from" a payer. "Debited from HDFC Bank" names the bank.
_PAID_TO = re.compile(r"\b(?:at|to|towards|for|info[:\s])\s*" + _NAME + _MERCHANT_END)
_RECEIVED_FROM = re.compile(r"\b(?:from|by|info[:\s])\s*" + _NAME + _MERCHANT_END)
_NOT_A_MERCHANT = re.compile(
    r"^(?:your|you|a/?c|acct|account|card|bank|upi|neft|imps|rtgs|rs|inr|the|xx|\d+|ref|credit|debit)\b",
    re.I,
)
_DATE_NUMERIC = re.compile(r"\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})\b")
_DATE_ISO = re.compile(r"\b(\d{4})-(\d{2})-(\d{2})\b")
_DATE_NAMED = re.compile(r"\b(\d{1,2})[-/ ]?([A-Za-z]{3,9})[-/ ,]*(\d{2,4})\b")
_MONTHS = {m: i for i, m in enumerate(
    ("jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"), start=1
)}
_MAX_AGE_OF_SMS_DATE = timedelta(days=90)


@dataclass
class ParsedSms:
    is_transaction: bool
    reason: Optional[str] = None  # why it isn't a transaction
    type: Optional[str] = None  # "expense" | "income"
    amount: Optional[float] = None
    merchant: Optional[str] = None
    account_last4: Optional[str] = None
    payment_method: Optional[str] = None
    date: Optional[datetime] = None
    reference: Optional[str] = None
    external_id: Optional[str] = None

    def to_dict(self) -> Dict[str, Any]:
        return asdict(self)


def _extract_amount(body: str) -> Optional[float]:
    for match in _AMOUNT.finditer(body):
        if _NOT_THE_AMOUNT.search(body[max(0, match.start() - 25): match.start()]):
            continue
        try:
            amount = float(match.group(1).replace(",", ""))
        except ValueError:
            continue
        if amount > 0:
            return amount
    return None


def _clean_merchant(raw: str) -> Optional[str]:
    name = raw.strip(" .-_")
    name = re.sub(r"\s+", " ", name)
    if len(name) < 2 or _NOT_A_MERCHANT.match(name):
        return None
    return name.title() if name.isupper() else name


def _extract_merchant(body: str, kind: str) -> Optional[str]:
    upi = _UPI_PATH.search(body)
    if upi:
        cleaned = _clean_merchant(upi.group(1))
        if cleaned:
            return cleaned
    vpa = _VPA.search(body)
    if vpa:
        # swiggy.in@axisbank -> Swiggy
        cleaned = _clean_merchant(re.split(r"[.\-_]", vpa.group(1))[0])
        if cleaned and not cleaned.isdigit():
            return cleaned.capitalize()
    for match in (_PAID_TO if kind == "expense" else _RECEIVED_FROM).finditer(body):
        cleaned = _clean_merchant(match.group(1))
        if cleaned:
            return cleaned
    return None


def _payment_method(body: str) -> str:
    lower = body.lower()
    if re.search(r"\b(upi|vpa|gpay|google pay|phonepe|paytm|bhim)\b", lower) or _VPA.search(body):
        return "upi"
    if "card" in lower:
        return "card"
    if re.search(r"\b(neft|imps|rtgs|net ?banking)\b", lower):
        return "netbanking"
    if re.search(r"\b(atm|withdrawn|cash)\b", lower):
        return "cash"
    return "other"


def _build_date(year: int, month: int, day: int) -> Optional[datetime]:
    try:
        return datetime(year + 2000 if year < 100 else year, month, day)
    except ValueError:
        return None


def _extract_date(body: str, received_at: datetime) -> datetime:
    """The date in the message if it's believable, otherwise when the SMS arrived."""
    received = received_at.replace(tzinfo=None)
    candidates = []
    iso = _DATE_ISO.search(body)
    if iso:
        candidates.append(_build_date(int(iso[1]), int(iso[2]), int(iso[3])))
    named = _DATE_NAMED.search(body)
    if named and named[2][:3].lower() in _MONTHS:
        candidates.append(_build_date(int(named[3]), _MONTHS[named[2][:3].lower()], int(named[1])))
    numeric = _DATE_NUMERIC.search(body)
    if numeric:  # Indian banks write day first
        candidates.append(_build_date(int(numeric[3]), int(numeric[2]), int(numeric[1])))

    for found in candidates:
        if found and received - _MAX_AGE_OF_SMS_DATE <= found <= received + timedelta(days=1):
            # Keep the arrival time when it's the same day: the message only gives a date.
            return received if found.date() == received.date() else found
    return received


def _fingerprint(amount: float, kind: str, sender: str, reference: Optional[str], when: datetime) -> str:
    # With no reference number the minute of arrival tells two equal payments apart.
    identity = reference or f"{sender}|{when:%Y%m%d%H%M}"
    return hashlib.sha256(f"sms|{amount:.2f}|{kind}|{identity}".encode()).hexdigest()


def parse_sms(sender: str, body: str, received_at: datetime) -> ParsedSms:
    sender = sender.strip().upper()
    if not (_BUSINESS_SENDER.match(sender) or _SHORT_CODE.match(sender)):
        return ParsedSms(False, reason="not_a_business_sender")
    if _OTP.search(body):
        return ParsedSms(False, reason="otp")
    if _NOT_DONE.search(body):
        return ParsedSms(False, reason="not_a_completed_transaction")

    if _PROMO.search(body) and not _COMPLETED.search(body):
        return ParsedSms(False, reason="promotional")

    debit, credit = _DEBIT.search(body), _CREDIT.search(body)
    if not debit and not credit:
        return ParsedSms(False, reason="no_transaction_found")

    amount = _extract_amount(body)
    if amount is None:
        return ParsedSms(False, reason="no_amount")

    # When both appear the first decides: "Rs 500 debited from your a/c, credited to X".
    is_debit = bool(debit) and (not credit or debit.start() < credit.start())
    kind = "expense" if is_debit else "income"

    account = _ACCOUNT.search(body)
    reference = _REFERENCE.search(body)
    when = _extract_date(body, received_at)
    # Strip the DLT prefix and suffix so VM-HDFCBK and BP-HDFCBK-S count as the same bank.
    brand = re.sub(r"^[A-Z0-9]{2}-|-[A-Z]$", "", sender)
    ref_value = reference.group(1) if reference else None

    return ParsedSms(
        is_transaction=True,
        type=kind,
        amount=amount,
        merchant=_extract_merchant(body, kind),
        account_last4=account.group(1)[-4:] if account else None,
        payment_method=_payment_method(body),
        date=when,
        reference=ref_value,
        external_id=_fingerprint(amount, kind, brand, ref_value, received_at.replace(tzinfo=None)),
    )
