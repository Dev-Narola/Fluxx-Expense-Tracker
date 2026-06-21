"""
MongoDB Index Creation Script

This script creates required compound indexes to improve the performance
of analytics aggregations and large collection queries.

Usage:
  python scripts/create_indexes.py
"""
import asyncio
import logging
from motor.motor_asyncio import AsyncIOMotorClient
import pymongo

from app.core.config import settings

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

async def create_indexes():
    client = AsyncIOMotorClient(settings.MONGODB_URI)
    db = client[settings.MONGODB_DB_NAME]

    logger.info("Creating indexes for Expenses...")
    # Index for analytics overview and categories
    await db["Expense"].create_index(
        [("user_id", pymongo.ASCENDING), ("is_deleted", pymongo.ASCENDING), ("date", pymongo.DESCENDING)],
        background=True
    )
    await db["Expense"].create_index(
        [("user_id", pymongo.ASCENDING), ("category_id", pymongo.ASCENDING)],
        background=True
    )

    logger.info("Creating indexes for IncomeEntry...")
    await db["IncomeEntry"].create_index(
        [("user_id", pymongo.ASCENDING), ("date", pymongo.DESCENDING)],
        background=True
    )

    logger.info("Creating indexes for WalletTransaction...")
    await db["WalletTransaction"].create_index(
        [("user_id", pymongo.ASCENDING), ("wallet_id", pymongo.ASCENDING), ("date", pymongo.DESCENDING)],
        background=True
    )

    logger.info("Indexes created successfully!")
    client.close()

if __name__ == "__main__":
    asyncio.run(create_indexes())
