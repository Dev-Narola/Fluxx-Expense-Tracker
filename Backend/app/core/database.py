"""
MongoDB database initialization with Beanie ODM.
"""
from typing import cast
from motor.motor_asyncio import AsyncIOMotorClient
from beanie import init_beanie
from beanie.odm.utils.init import AsyncDatabase

from app.core.config import settings


async def init_db():
    """Initialize MongoDB connection and Beanie ODM."""
    client = AsyncIOMotorClient(settings.MONGODB_URI)
    db = cast(AsyncDatabase, client[settings.MONGODB_DB_NAME])

    # Import all document models
    from app.models.user import User
    from app.models.wallet import Wallet
    from app.models.wallet_transaction import WalletTransaction
    from app.models.expense import Expense
    from app.models.expense_category import ExpenseCategory
    from app.models.subscription import Subscription
    from app.models.income_entry import IncomeEntry
    from app.models.contact import Contact
    from app.models.ledger_entry import LedgerEntry

    await init_beanie(
        database=db,
        document_models=[
            User,
            Wallet,
            WalletTransaction,
            Expense,
            ExpenseCategory,
            Subscription,
            IncomeEntry,
            Contact,
            LedgerEntry,
        ],
    )
