"""
QStash signature verification — dependency for ``/internal/*`` routes.

Every request QStash makes to our app carries an ``Upstash-Signature``
header that is an HMAC-SHA256 of the raw request body keyed by the
current (or next, during rotation) signing secret. See Upstash docs:
https://upstash.com/docs/qstash/how-to/signature

We implement verification manually rather than pulling in
``@upstash/qstash`` (which is JS-only); the algorithm is small.
"""
from __future__ import annotations

import hashlib
import hmac
import logging
import os

from fastapi import HTTPException, Request, status

logger = logging.getLogger(__name__)


def _compute_signature(secret: str, body: bytes) -> str:
    return hmac.new(
        secret.encode("utf-8"),
        body,
        hashlib.sha256,
    ).hexdigest()


async def verify_qstash_signature(request: Request) -> None:
    """Reject requests not signed by QStash.

    Returns ``None`` on success; raises 401 otherwise. Designed to be used
    as a FastAPI dependency on every ``/internal/*`` route.
    """
    signature = request.headers.get("Upstash-Signature")
    if not signature:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing Upstash-Signature header",
        )

    current = os.getenv("QSTASH_CURRENT_SIGNING_KEY", "")
    next_key = os.getenv("QSTASH_NEXT_SIGNING_KEY", "")

    if not current:
        logger.error(
            "QSTASH_CURRENT_SIGNING_KEY not configured — refusing request",
        )
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="QStash signing key not configured",
        )

    body = await request.body()

    expected_current = _compute_signature(current, body)
    if hmac.compare_digest(signature, expected_current):
        return

    if next_key:
        expected_next = _compute_signature(next_key, body)
        if hmac.compare_digest(signature, expected_next):
            return

    logger.warning("QStash signature mismatch on %s", request.url.path)
    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid QStash signature",
    )