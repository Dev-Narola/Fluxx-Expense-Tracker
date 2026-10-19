"""
QStash client for dispatching background work to ourselves over HTTP.

After the Celery → QStash migration, every previously-Celery task is now
triggered by publishing a JSON payload to one of our own
``/internal/tasks/{name}`` endpoints. QStash then delivers the request,
with retries, dead-letter handling, and (for periodic jobs) cron-based
scheduling.

Public API:

* :func:`publish_task` — fire-and-forget enqueue of a task payload.
* :func:`publish_task_delayed` — same, but executed after a delay.

Both return the QStash ``messageId`` so callers can correlate logs.
"""
from __future__ import annotations

import logging
import os
from typing import Any, Dict, Optional

import httpx

logger = logging.getLogger(__name__)

QSTASH_BASE = "https://qstash.upstash.io/v2"


class QStashClient:
    def __init__(self) -> None:
        token = os.getenv("QSTASH_TOKEN", "")
        if not token:
            raise RuntimeError("QSTASH_TOKEN is not configured")
        self._client = httpx.AsyncClient(
            base_url=QSTASH_BASE,
            headers={
                "Authorization": f"Bearer {token}",
                "Content-Type": "application/json",
            },
            timeout=httpx.Timeout(10.0, connect=5.0),
        )

    async def publish_json(
        self,
        url: str,
        body: Dict[str, Any],
        *,
        delay: Optional[str] = None,
        retries: int = 3,
    ) -> str:
        """Publish a JSON payload to ``url`` via QStash.

        ``delay`` may be a QStash duration string (``"30s"``, ``"5m"``, …)
        or an absolute UNIX timestamp as a string.

        Returns the ``messageId`` for log correlation.
        """
        # QStash requires absolute URLs — guard against relative paths.
        if not url.startswith(("http://", "https://")):
            raise ValueError(f"QStash URL must be absolute: {url!r}")

        # QStash API: destination goes in the path, options in Upstash-* headers,
        # and the request body is forwarded to the destination verbatim.
        headers: Dict[str, str] = {"Upstash-Retries": str(retries)}
        if delay:
            headers["Upstash-Delay"] = delay

        r = await self._client.post(f"/publish/{url}", headers=headers, json=body)
        r.raise_for_status()
        data = r.json()
        message_id = data.get("messageId", "")
        logger.debug(
            "QStash publish ok: url=%s msg_id=%s delay=%s",
            url,
            message_id,
            delay,
        )
        return message_id

    async def close(self) -> None:
        await self._client.aclose()


# ── Module-level singleton + convenience helpers ────────────────────────

_client: Optional[QStashClient] = None


def _internal_url(task_name: str) -> str:
    """Resolve ``/internal/tasks/<name>`` to an absolute URL."""
    base = os.getenv("APP_URL", "").rstrip("/")
    if not base:
        raise RuntimeError(
            "APP_URL is not set — QStash needs an absolute task URL",
        )
    return f"{base}/internal/tasks/{task_name}"


async def publish_task(
    task_name: str,
    payload: Dict[str, Any],
    *,
    delay: Optional[str] = None,
    retries: int = 3,
) -> str:
    """Publish a payload to the internal endpoint that runs ``task_name``.

    This replaces ``celery_app.send_task(...)`` / ``task.delay(...)``.
    """
    global _client
    if _client is None:
        _client = QStashClient()
    return await _client.publish_json(
        _internal_url(task_name),
        payload,
        delay=delay,
        retries=retries,
    )


async def close_qstash() -> None:
    global _client
    if _client is not None:
        await _client.close()
        _client = None