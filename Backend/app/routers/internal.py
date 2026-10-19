"""
Internal task endpoints — invoked exclusively by QStash.

Every route here is guarded by :func:`verify_qstash_signature`, so only
requests carrying a valid ``Upstash-Signature`` header (computed with
``QSTASH_CURRENT_SIGNING_KEY``) reach the handlers.

URL pattern: ``POST /internal/tasks/{task_name}``

The ``task_name`` is a stable slug — QStash schedules and call sites in
``app/routers/export.py`` / ``app/background/notification_tasks.py``
publish to these URLs via :mod:`app.services.qstash_client`.
"""
from __future__ import annotations

import logging
from typing import Any, Awaitable, Callable, Dict

from fastapi import APIRouter, Depends, HTTPException, Request, status

from app.background import (
    export_tasks,
    maintenance_tasks,
    notification_tasks,
)
from app.utils.qstash_verify import verify_qstash_signature

logger = logging.getLogger(__name__)

router = APIRouter(
    prefix="/internal/tasks",
    tags=["internal"],
)

# ── Task registry ───────────────────────────────────────────────────────

TaskHandler = Callable[[Dict[str, Any]], Awaitable[Any]]

# Export/notification tasks take keyword args (they're also called directly
# in-process); the periodic ones take the raw payload dict.
_TASK_REGISTRY: Dict[str, TaskHandler] = {
    "dispatch_notification": lambda p: notification_tasks.dispatch_notification(**p),
    "process_export_job": lambda p: export_tasks.process_export(**p),
    "process_recurring_expenses": maintenance_tasks.process_recurring_expenses,
    "process_subscriptions": maintenance_tasks.process_subscriptions,
    "process_pending_notifications": maintenance_tasks.process_pending_notifications,
}


# ── Routes ──────────────────────────────────────────────────────────────


@router.post(
    "/{task_name}",
    dependencies=[Depends(verify_qstash_signature)],
)
async def run_task(task_name: str, request: Request) -> Dict[str, Any]:
    """Dispatch a QStash-delivered task to its handler.

    Returns 200 with the handler's return value on success. Returns 404
    if ``task_name`` is not in the registry — QStash will retry up to
    its configured limit, after which the message lands in the DLQ.

    Only QStash-signed requests reach the handler — every other caller
    is rejected with 401 by :func:`verify_qstash_signature`.
    """
    handler = _TASK_REGISTRY.get(task_name)
    if handler is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Unknown task: {task_name}",
        )

    try:
        body: Dict[str, Any] = await request.json()
    except Exception:
        # Some tasks (e.g. the periodic ones) accept an empty payload.
        body = {}

    logger.info("Internal task %s invoked with keys=%s", task_name, list(body.keys()))
    result = await handler(body)
    return {"ok": True, "result": result}


@router.get("/")
async def list_tasks() -> Dict[str, Any]:
    """List registered task names. Useful for ops debugging.

    Not protected by QStash signature — it carries no sensitive data,
    just lets you confirm registration without a deploy.
    """
    return {"tasks": sorted(_TASK_REGISTRY.keys())}