"""One-off: unset the "000000" placeholder PIN that old builds gave every new user.

Affected users are asked to set a real PIN by the app the next time it's needed.
Safe to re-run.

    cd Backend
    python scripts/clear_placeholder_pins.py
"""
import asyncio
import os
import sys
from typing import cast

sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from beanie import init_beanie
from beanie.odm.utils.init import AsyncDatabase
from motor.motor_asyncio import AsyncIOMotorClient

from app.core.config import settings
from app.models.user import User
from app.utils.security import verify_pin


async def main() -> None:
    client = AsyncIOMotorClient(settings.MONGODB_URI)
    await init_beanie(
        database=cast(AsyncDatabase, client[settings.MONGODB_DB_NAME]),
        document_models=[User],
    )
    cleared = 0
    async for user in User.find({"pin_hash": {"$ne": None}}):
        if user.pin_hash and verify_pin("000000", user.pin_hash):
            await User.find_one(User.id == user.id).update({"$set": {"pin_hash": None}})
            cleared += 1
    print(f"Cleared placeholder PIN on {cleared} user(s).")


if __name__ == "__main__":
    asyncio.run(main())
