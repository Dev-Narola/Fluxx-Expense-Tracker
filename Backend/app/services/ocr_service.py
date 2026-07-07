"""
OCR service.

Production: Google Cloud Vision via REST. The service-account credentials can
come from either the JSON file at ``GOOGLE_CLOUD_VISION_KEY`` (legacy) or the
unified ``FIREBASE_CREDENTIALS_JSON`` env var (preferred — same service account
can be used for FCM + Vision).

Fallback: when no credentials are configured (e.g. local dev), the service
returns a *clearly-marked* stub result so the rest of the app keeps working,
but logs a warning every call. The mobile app should treat ``confidence < 0.7``
as "user must confirm".

The previous version of this module returned a hardcoded ``Starbucks / ₹499``
payload for every image — users could not trust the values.
"""
from __future__ import annotations

import asyncio
import json
import logging
import os
import re
from datetime import datetime
from typing import Any, Dict, List, Optional

import httpx

logger = logging.getLogger(__name__)


# ── Tunables ───────────────────────────────────────────────────────────
_VISION_ENDPOINT = (
    "https://vision.googleapis.com/v1/images:annotate"
)
_CONFIDENCE_THRESHOLD = 0.65
_HTTP_TIMEOUT = 15.0


# ── Public entry point ─────────────────────────────────────────────────


class OCRService:
    @staticmethod
    async def extract_bill_data(image_url: str) -> Dict[str, Any]:
        """
        Extract bill data (amount, merchant, date) from an image URL.

        Returns a dict with the following shape::

            {
                "amount": float | None,
                "merchant": str | None,
                "date": str | None,             # ISO date
                "confidence": float,             # 0..1
                "raw_text": str | None,
                "source": "google_vision" | "stub",
            }

        The caller (mobile app) is responsible for letting the user confirm
        before saving the expense — we explicitly mark low-confidence results.
        """
        creds = _resolve_credentials()
        if not creds:
            return _stub_result(
                reason="Google Vision credentials not configured"
            )

        try:
            text = await _call_google_vision(image_url, creds)
        except httpx.HTTPError as exc:
            logger.exception("Google Vision call failed: %s", exc)
            return _stub_result(reason=f"network error: {exc.__class__.__name__}")
        except Exception as exc:
            logger.exception("OCR unexpected error: %s", exc)
            return _stub_result(reason=str(exc))

        if not text:
            return _stub_result(reason="no text detected in image")

        amount = _extract_amount(text)
        merchant = _extract_merchant(text)
        date_str = _extract_date(text)
        confidence = _score_confidence(amount, merchant, text)

        return {
            "amount": amount,
            "merchant": merchant,
            "date": date_str,
            "confidence": round(confidence, 2),
            "raw_text": text,
            "source": "google_vision",
        }


# ── Credential resolution ──────────────────────────────────────────────


def _resolve_credentials() -> Optional[Dict[str, Any]]:
    """
    Resolve the service-account JSON used to mint OAuth tokens for Vision API.

    Order:
      1. ``FIREBASE_CREDENTIALS_JSON`` env var (preferred — already required for FCM).
      2. ``GOOGLE_CLOUD_VISION_KEY`` env var — may be a path *or* raw JSON.
      3. ``config/firebase-adminsdk.json`` (dev convenience).
    """
    env_json = os.getenv("FIREBASE_CREDENTIALS_JSON")
    if env_json:
        try:
            return json.loads(env_json)
        except json.JSONDecodeError:
            logger.warning("FIREBASE_CREDENTIALS_JSON is not valid JSON")

    legacy = os.getenv("GOOGLE_CLOUD_VISION_KEY")
    if legacy:
        if os.path.isfile(legacy):
            try:
                with open(legacy, "r", encoding="utf-8") as fh:
                    return json.load(fh)
            except OSError as exc:
                logger.warning("Cannot read GOOGLE_CLOUD_VISION_KEY file: %s", exc)
        else:
            try:
                return json.loads(legacy)
            except json.JSONDecodeError:
                logger.warning("GOOGLE_CLOUD_VISION_KEY is not valid JSON")

    fallback = "config/firebase-adminsdk.json"
    if os.path.exists(fallback):
        try:
            with open(fallback, "r", encoding="utf-8") as fh:
                return json.load(fh)
        except OSError as exc:
            logger.warning("Cannot read fallback credentials: %s", exc)

    return None


# ── Google Vision call ─────────────────────────────────────────────────


async def _call_google_vision(image_url: str, creds: Dict[str, Any]) -> str:
    """Call Google Vision's DOCUMENT_TEXT_DETECTION and return the raw text."""
    token = await _get_access_token(creds)

    payload = {
        "requests": [
            {
                "image": {"source": {"imageUri": image_url}},
                "features": [{"type": "DOCUMENT_TEXT_DETECTION"}],
                "imageContext": {"languageHints": ["en"]},
            }
        ]
    }
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(timeout=_HTTP_TIMEOUT) as client:
        resp = await client.post(
            _VISION_ENDPOINT, headers=headers, json=payload
        )
        resp.raise_for_status()
        body = resp.json()

    responses: List[Dict[str, Any]] = body.get("responses", [])
    if not responses:
        return ""
    full_text: str = (
        responses[0].get("fullTextAnnotation", {}).get("text", "") or ""
    )
    return full_text.strip()


async def _get_access_token(creds: Dict[str, Any]) -> str:
    """
    Mint a Google OAuth2 access token from a service-account JSON using
    the JWT-bearer flow. We avoid the ``google-auth`` package so the worker
    doesn't need an extra runtime dep.
    """
    import time
    import cryptography  # noqa: F401  — ensures cryptography is installed
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import padding
    import base64

    required = ("client_email", "private_key", "token_uri")
    for key in required:
        if key not in creds:
            raise ValueError(f"credentials missing required field: {key}")

    now = int(time.time())
    header = {"alg": "RS256", "typ": "JWT"}
    claim = {
        "iss": creds["client_email"],
        "scope": "https://www.googleapis.com/auth/cloud-vision",
        "aud": creds["token_uri"],
        "iat": now,
        "exp": now + 3600,
    }

    def _b64(obj: Dict[str, Any]) -> str:
        raw = json.dumps(obj, separators=(",", ":")).encode("utf-8")
        return base64.urlsafe_b64encode(raw).rstrip(b"=").decode("ascii")

    signing_input = (
        _b64(header).encode("ascii") + b"." + _b64(claim).encode("ascii")
    )

    private_key = serialization.load_pem_private_key(
        creds["private_key"].encode("utf-8"), password=None
    )
    signature = private_key.sign(
        signing_input, padding.PKCS1v15(), hashes.SHA256()
    )
    jwt_token = (
        signing_input.decode("ascii")
        + "."
        + base64.urlsafe_b64encode(signature).rstrip(b"=").decode("ascii")
    )

    async with httpx.AsyncClient(timeout=10.0) as client:
        resp = await client.post(
            creds["token_uri"],
            data={
                "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                "assertion": jwt_token,
            },
        )
        resp.raise_for_status()
        return resp.json()["access_token"]


# ── Heuristic parsing ──────────────────────────────────────────────────


_AMOUNT_RE = re.compile(
    r"""
    (?:grand\s*total|total\s*amount|amount\s*due|total|net\s*amount)  # label
    \s*[:\-]?\s*
    (?:rs\.?|inr|₹|\$)?\s*
    (?P<amt>\d{1,3}(?:[,]\d{3})*(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)
    """,
    re.IGNORECASE | re.VERBOSE,
)
_AMOUNT_FALLBACK_RE = re.compile(
    r"(?:rs\.?|inr|₹|\$)\s*(\d+(?:\.\d{1,2})?)", re.IGNORECASE
)
_DATE_RES = [
    re.compile(r"\b(\d{1,2}[/-]\d{1,2}[/-]\d{2,4})\b"),
    re.compile(r"\b(\d{4}[/-]\d{1,2}[/-]\d{1,2})\b"),
    re.compile(
        r"\b(\d{1,2}\s+(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)"
        r"[a-z]*\s+\d{2,4})\b",
        re.IGNORECASE,
    ),
]


def _extract_amount(text: str) -> Optional[float]:
    matches = _AMOUNT_RE.findall(text)
    if matches:
        return _to_float(matches[0])
    # Fallback: largest currency-prefixed number in the text.
    candidates = [
        _to_float(m) for m in _AMOUNT_FALLBACK_RE.findall(text) if _to_float(m)
    ]
    if not candidates:
        return None
    return max(candidates)  # total amounts tend to be the largest


def _to_float(raw: str) -> Optional[float]:
    cleaned = raw.replace(",", "").strip()
    try:
        value = float(cleaned)
        return value if value > 0 else None
    except ValueError:
        return None


def _extract_merchant(text: str) -> Optional[str]:
    """Take the first non-empty line, after stripping obvious noise."""
    for line in text.splitlines():
        candidate = line.strip()
        if not candidate:
            continue
        if len(candidate) < 3:
            continue
        # Skip lines that are clearly amounts or dates only.
        if re.fullmatch(r"[\d\s,./:\-₹$]+", candidate):
            continue
        return candidate[:80]
    return None


def _extract_date(text: str) -> Optional[str]:
    for rx in _DATE_RES:
        m = rx.search(text)
        if not m:
            continue
        raw = m.group(1)
        for fmt in (
            "%d/%m/%Y",
            "%d-%m-%Y",
            "%Y-%m-%d",
            "%Y/%m/%d",
            "%d %b %Y",
            "%d %B %Y",
        ):
            try:
                return datetime.strptime(raw, fmt).date().isoformat()
            except ValueError:
                continue
        return raw  # best-effort raw value
    return None


def _score_confidence(
    amount: Optional[float],
    merchant: Optional[str],
    text: str,
) -> float:
    score = 0.0
    if amount is not None:
        score += 0.55
    if merchant:
        score += 0.25
    if text and len(text) >= 20:
        score += 0.10
    if any(token in text.lower() for token in ("total", "amount", "₹", "inr")):
        score += 0.10
    return min(score, 1.0)


def _stub_result(reason: str) -> Dict[str, Any]:
    """
    A no-credentials fallback. Crucially:
      * ``source = "stub"`` so the mobile app can hide the suggestions.
      * ``confidence = 0.0`` — never accept silently.
      * ``amount`` is None — never feed fake numbers into the database.
    """
    logger.warning("OCR stub result (%s); configure Google Vision.", reason)
    return {
        "amount": None,
        "merchant": None,
        "date": None,
        "confidence": 0.0,
        "raw_text": None,
        "source": "stub",
        "reason": reason,
    }