"""
QStash signature verification — dependency for ``/internal/*`` routes.

Every request QStash makes to our app carries an ``Upstash-Signature``
header: a JWT signed (HS256) with the current — or, during rotation, the
next — signing key. Its claims must have ``iss == "Upstash"``, ``sub`` equal
to the URL QStash called, valid ``exp``/``nbf``, and ``body`` equal to the
base64url SHA-256 of the raw request body.
See https://upstash.com/docs/qstash/howto/signature
"""
from __future__ import annotations

import base64
import hashlib
import logging
import os

from fastapi import HTTPException, Request, status
from jose import JWTError, jwt

logger = logging.getLogger(__name__)


def _body_hash(body: bytes) -> str:
    return base64.urlsafe_b64encode(hashlib.sha256(body).digest()).decode().rstrip("=")


def _verify_with_key(token: str, key: str, body: bytes, url: str) -> bool:
    try:
        claims = jwt.decode(
            token,
            key,
            algorithms=["HS256"],
            issuer="Upstash",
            # `sub` is the destination URL; checked below so a proxy-rewritten
            # scheme (http vs https behind Render's TLS terminator) still matches.
            options={"verify_aud": False, "verify_sub": False},
        )
    except JWTError:
        return False

    if claims.get("body", "").rstrip("=") != _body_hash(body):
        return False

    sub = str(claims.get("sub", ""))
    expected = os.getenv("APP_URL", "").rstrip("/")
    path = url.split("://", 1)[-1].split("/", 1)[-1]
    if expected and sub != f"{expected}/{path}":
        return False
    return True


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
    url = str(request.url)

    for key in (current, next_key):
        if key and _verify_with_key(signature, key, body, url):
            return

    logger.warning("QStash signature mismatch on %s", request.url.path)
    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid QStash signature",
    )
