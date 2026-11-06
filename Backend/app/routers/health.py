"""Health check used by Render and uptime monitors."""
import logging

from fastapi import APIRouter, Request
from fastapi.responses import JSONResponse

from app.core.config import settings
from app.core.limiter import limiter

logger = logging.getLogger(__name__)
router = APIRouter(tags=["Health"])


@router.get("/health")
@limiter.exempt
async def health_check(request: Request) -> JSONResponse:
    """200 when MongoDB answers, 503 otherwise.

    Redis isn't pinged: Render calls this every few seconds, which would burn
    through Upstash's daily command allowance. Errors go to the logs, not the
    response, because this endpoint is public.
    """
    try:
        await request.app.state.mongodb_client.admin.command("ping")
    except Exception:
        logger.exception("Health check: MongoDB unreachable")
        return JSONResponse(status_code=503, content={"status": "unavailable"})
    return JSONResponse(content={"status": "ok", "version": settings.APP_VERSION})
