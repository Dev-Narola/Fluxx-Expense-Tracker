"""Record sensitive account actions (wallet adjustments, PIN/password changes...)."""
import logging
from typing import Any

from starlette.requests import Request

from app.core.limiter import client_ip
from app.models.audit_log import AuditLog

logger = logging.getLogger(__name__)


async def record_audit(request: Request, user_id: Any, action: str, **details: Any) -> None:
    """Write one audit entry with the caller's IP and user agent.

    Never raises: the action has already happened, so a failed audit write
    is logged rather than turned into an error for the user.
    """
    ip = client_ip(request)
    logger.info("audit action=%s user=%s ip=%s", action, user_id, ip)
    try:
        await AuditLog(
            user_id=str(user_id),
            action=action,
            ip=ip,
            user_agent=request.headers.get("user-agent"),
            details=details,
        ).insert()
    except Exception:
        logger.exception("Audit write failed: action=%s user=%s", action, user_id)
