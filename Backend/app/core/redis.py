"""
Upstash Redis REST client — drop-in async replacement for ``redis.asyncio``.

The original code used ``redis.asyncio`` directly because Render hosted a
co-located Redis instance for Celery + cache. After the QStash refactor we
no longer need a TCP Redis, but the application still uses Redis for:

* OTP storage (``app/services/otp_service.py``)
* Refresh-token blacklist (``app/routers/auth.py``)

We keep those features by swapping the client to Upstash's HTTP REST API.
The methods used by the app — ``get``, ``setex``, ``delete``, ``ping`` —
have identical signatures, so call-sites stay untouched.
"""
from __future__ import annotations

import logging
import os
from typing import Iterable, Optional

import httpx

logger = logging.getLogger(__name__)


class UpstashRedis:
    """Minimal async client covering the 4 ops our app actually uses."""

    def __init__(self, url: str, token: str) -> None:
        if not url or not token:
            raise RuntimeError(
                "UPSTASH_REDIS_REST_URL and UPSTASH_REDIS_REST_TOKEN are required",
            )
        self._url = url.rstrip("/")
        self._client = httpx.AsyncClient(
            base_url=self._url,
            headers={"Authorization": f"Bearer {token}"},
            timeout=httpx.Timeout(10.0, connect=5.0),
        )

    # ── Commands used by the app ────────────────────────────────────────

    async def get(self, key: str) -> Optional[str]:
        """Return the string value at ``key`` or ``None`` if missing."""
        r = await self._client.post(f"/get/{key}")
        r.raise_for_status()
        result = r.json().get("result")
        # Upstash returns null for missing keys.
        return result

    async def setex(self, key: str, ttl_seconds: int, value: str) -> None:
        """Set ``key`` with TTL (seconds)."""
        r = await self._client.post(
            f"/setex/{key}/{ttl_seconds}",
            content=value,
            headers={"Content-Type": "text/plain"},
        )
        r.raise_for_status()

    async def delete(self, *keys: str) -> None:
        """Delete one or more keys."""
        flat: Iterable[str] = keys
        keys_list = [k for k in flat if k]
        if not keys_list:
            return
        r = await self._client.post("/del/" + "/".join(keys_list))
        r.raise_for_status()

    async def ping(self) -> bool:
        """Health check — returns True if Upstash responds PONG."""
        r = await self._client.get("/ping")
        return r.json().get("result") == "PONG"

    # ── Lifecycle ───────────────────────────────────────────────────────

    async def close(self) -> None:
        await self._client.aclose()


# ── Module-level singleton (mirrors the old ``redis_client`` global) ────

_client: Optional[UpstashRedis] = None


async def init_redis() -> None:
    """Initialise the Upstash client. Safe to call more than once."""
    global _client
    if _client is not None:
        return

    url = os.getenv("UPSTASH_REDIS_REST_URL", "")
    token = os.getenv("UPSTASH_REDIS_REST_TOKEN", "")

    if not url or not token:
        logger.warning(
            "Upstash Redis not configured (UPSTASH_REDIS_REST_URL / _TOKEN). "
            "OTP + token-blacklist features will be disabled.",
        )
        return

    _client = UpstashRedis(url=url, token=token)
    pong = await _client.ping()
    logger.info("Upstash Redis initialised (ping=%s).", pong)


async def get_redis() -> UpstashRedis:
    """Return the live Upstash client. Raises if not configured."""
    if _client is None:
        await init_redis()
    if _client is None:
        raise RuntimeError("Upstash Redis is not configured.")
    return _client


async def close_redis() -> None:
    """Close the HTTP client during shutdown."""
    global _client
    if _client is not None:
        await _client.close()
        _client = None