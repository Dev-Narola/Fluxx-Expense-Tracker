import redis.asyncio as redis
from typing import Optional

from app.core.config import settings

redis_client: Optional[redis.Redis] = None


async def init_redis():
    """Initialize async Redis client."""
    global redis_client
    redis_client = redis.from_url(
        settings.REDIS_URL,
        encoding="utf-8",
        decode_responses=True,
    )


async def get_redis() -> redis.Redis:
    """Dependency to get Redis client."""
    if redis_client is None:
        await init_redis()
    assert redis_client is not None
    return redis_client


async def close_redis():
    """Close Redis connection."""
    if redis_client is not None:
        await redis_client.close()
