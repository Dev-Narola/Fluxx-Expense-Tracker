import logging
from typing import Any, List, Optional
from fastapi import HTTPException
from motor.motor_asyncio import AsyncIOMotorCollection

logger = logging.getLogger(__name__)

async def safe_aggregate(
    collection: AsyncIOMotorCollection,
    pipeline: List[dict],
    default_empty: Optional[Any] = None,
    raise_on_error: bool = True
) -> Any:
    """
    Safely executes a MongoDB aggregation pipeline.
    Fixes the AsyncIOMotorLatentCommandCursor await error by 
    correctly iterating the latent cursor.
    """
    try:
        # DO NOT await the aggregate call. It returns a latent command cursor.
        cursor = collection.aggregate(pipeline)
        # Instead, await the to_list method
        result = await cursor.to_list(length=None)
        return result
    except Exception as e:
        logger.exception(f"MongoDB Aggregation failed on collection {collection.name}. Pipeline: {pipeline}")
        if raise_on_error:
            raise HTTPException(
                status_code=500,
                detail="Database aggregation error"
            )
        return default_empty if default_empty is not None else []
