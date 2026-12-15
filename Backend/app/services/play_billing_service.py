"""Checks Flux Pro subscriptions with Google Play (Play Developer API, subscriptionsv2).

The app never decides that someone is Pro: it sends the purchase token here, and only
Google's answer sets ``pro_until``. The service account needs "View financial data" access
in Play Console (Users and permissions). The Firebase service account can be used for this.
"""
from __future__ import annotations

import asyncio
import hashlib
import json
import logging
from datetime import datetime
from typing import Any, Dict, Optional, Tuple
from urllib.parse import quote

import httpx

from app.core.config import settings

logger = logging.getLogger(__name__)

_SCOPE = "https://www.googleapis.com/auth/androidpublisher"
# Canceled still counts: the user paid until the expiry time and just won't renew.
_ENTITLED = {
    "SUBSCRIPTION_STATE_ACTIVE",
    "SUBSCRIPTION_STATE_IN_GRACE_PERIOD",
    "SUBSCRIPTION_STATE_CANCELED",
}
_credentials: Any = None


class PlayBillingError(Exception):
    """The purchase couldn't be checked. The message is safe to show the user."""


def token_hash(purchase_token: str) -> str:
    return hashlib.sha256(purchase_token.encode()).hexdigest()


def _access_token() -> str:
    global _credentials
    from google.auth.transport.requests import Request
    from google.oauth2 import service_account

    if _credentials is None:
        raw = settings.GOOGLE_PLAY_CREDENTIALS_JSON or settings.FIREBASE_CREDENTIALS_JSON
        if not raw:
            raise PlayBillingError("Purchases can't be checked right now. Please try again later.")
        _credentials = service_account.Credentials.from_service_account_info(json.loads(raw), scopes=[_SCOPE])
    if not _credentials.valid:
        _credentials.refresh(Request())
    return _credentials.token


async def fetch_subscription(purchase_token: str) -> Dict[str, Any]:
    try:
        access = await asyncio.to_thread(_access_token)
    except PlayBillingError:
        raise
    except Exception as exc:  # bad JSON or Google auth down
        logger.warning("Play billing auth failed: %s", type(exc).__name__)
        raise PlayBillingError("Purchases can't be checked right now. Please try again later.") from exc
    url = (
        "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/"
        f"{settings.PLAY_PACKAGE_NAME}/purchases/subscriptionsv2/tokens/{quote(purchase_token, safe='')}"
    )
    try:
        async with httpx.AsyncClient(timeout=15) as client:
            response = await client.get(url, headers={"Authorization": f"Bearer {access}"})
    except httpx.HTTPError as exc:
        raise PlayBillingError("Google Play couldn't be reached. Please try again in a minute.") from exc
    if response.status_code in (400, 404, 410):
        raise PlayBillingError("Google Play doesn't recognise this purchase.")
    if response.status_code != 200:
        # 401/403 usually mean the service account hasn't been given access in Play Console.
        logger.warning("Play billing check returned %s", response.status_code)
        raise PlayBillingError("Purchases can't be checked right now. Please try again later.")
    return response.json()


def entitlement(data: Dict[str, Any]) -> Tuple[Optional[datetime], Optional[str]]:
    """(Pro until, product id). Pro until is None when the subscription gives nothing now."""
    items = data.get("lineItems") or []
    product = next((item.get("productId") for item in items if item.get("productId")), None)
    expiries = []
    for item in items:
        raw = item.get("expiryTime")
        if raw:
            expiries.append(datetime.fromisoformat(raw.replace("Z", "+00:00")))
    if data.get("subscriptionState") not in _ENTITLED or not expiries:
        return None, product
    return max(expiries), product
