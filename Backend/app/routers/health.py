"""
Health check endpoint for production monitoring.

Render uses this to determine service health. Load balancers, uptime monitors,
and deployment pipelines all depend on /health returning 200.
"""
from fastapi import APIRouter
from fastapi.responses import JSONResponse
from motor.motor_asyncio import AsyncIOMotorClient

from app.core.config import settings

router = APIRouter(tags=["Health"])


@router.get("/health")
async def health_check() -> JSONResponse:
    """
    Returns 200 if the API is up and core dependencies (MongoDB, Redis) are reachable.
    Returns 503 if any critical dependency is unreachable.

    Checked by: Render health checks, uptime monitors, deployment pipelines.
    """
    status_payload = {
        "status": "ok",
        "version": settings.APP_VERSION,
        "db": "unknown",
        "redis": "unknown",
    }

    # ── MongoDB ping ─────────────────────────────────────────────
    try:
        # Create a lightweight client just for the ping — avoids coupling to app.state
        client: AsyncIOMotorClient = AsyncIOMotorClient(
            settings.MONGODB_URI,
            serverSelectionTimeoutMS=3000,  # fail fast if Atlas is unreachable
        )
        await client.admin.command("ping")
        status_payload["db"] = "connected"
        client.close()
    except Exception as exc:
        status_payload["db"] = f"unreachable: {exc}"
        status_payload["status"] = "degraded"

    # ── Redis ping ───────────────────────────────────────────────
    try:
        from app.core.redis import get_redis
        redis = await get_redis()
        if redis is not None:
            pong = await redis.ping()
            status_payload["redis"] = "connected" if pong else "no pong"
        else:
            status_payload["redis"] = "not initialized"
    except Exception as exc:
        status_payload["redis"] = f"unreachable: {exc}"
        # Redis being down is non-critical — app can still serve requests
        # but rate limiting and token blacklisting will be degraded
        if status_payload["status"] == "ok":
            status_payload["status"] = "degraded"

    # Return 503 only if MongoDB (critical) is down
    is_healthy = status_payload["db"] == "connected"
    return JSONResponse(
        status_code=200 if is_healthy else 503,
        content=status_payload,
    )
