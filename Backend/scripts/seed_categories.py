import asyncio
import os
import sys
from typing import cast

# Add parent directory to path to import app modules
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from beanie import init_beanie
from motor.motor_asyncio import AsyncIOMotorClient
from beanie.odm.utils.init import AsyncDatabase

from app.core.config import settings
from app.models.expense_category import ExpenseCategory


DEFAULT_CATEGORIES = [
    {"name": "Food", "icon": "🍕", "color": "#FF6B6B"},
    {"name": "Transport", "icon": "🚗", "color": "#4ECDC4"},
    {"name": "Shopping", "icon": "🛒", "color": "#45B7D1"},
    {"name": "Health", "icon": "💊", "color": "#96CEB4"},
    {"name": "Entertainment", "icon": "🎬", "color": "#FFEAA7"},
    {"name": "Bills", "icon": "⚡", "color": "#DDA0DD"},
    {"name": "Education", "icon": "📚", "color": "#98D8C8"},
    {"name": "Other", "icon": "📦", "color": "#B4B2A9"},
]


async def seed():
    """Seed the database with default expense categories."""
    print(f"Connecting to MongoDB database {settings.MONGODB_DB_NAME}...")
    client = AsyncIOMotorClient(settings.MONGODB_URI)
    db = cast(AsyncDatabase, client[settings.MONGODB_DB_NAME])

    await init_beanie(database=db, document_models=[ExpenseCategory])

    print("Checking for existing default categories...")
    existing = await ExpenseCategory.find({"is_default": True}).to_list()
    existing_names = {cat.name for cat in existing}

    added_count = 0
    for cat_data in DEFAULT_CATEGORIES:
        if cat_data["name"] not in existing_names:
            new_cat = ExpenseCategory(
                user_id=None,
                name=cat_data["name"],
                icon=cat_data["icon"],
                color=cat_data["color"],
                is_default=True
            )
            await new_cat.insert()
            print(f"Added default category: {cat_data['name']}")
            added_count += 1
        else:
            print(f"Category already exists: {cat_data['name']}")

    print(f"Seeding complete. Added {added_count} new default categories.")


if __name__ == "__main__":
    asyncio.run(seed())
