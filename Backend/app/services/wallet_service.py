import logging
from datetime import datetime, timedelta, timezone
from typing import List, Dict, Any, Optional
from beanie import PydanticObjectId
from app.models.wallet import Wallet
from app.core.mongo_utils import safe_aggregate
from app.models.wallet_transaction import WalletTransaction, WalletTransactionType, WalletTransactionSource

logger = logging.getLogger(__name__)


async def _run_aggregation(pipeline: list) -> list:
    """Run a MongoDB aggregation pipeline on WalletTransaction collection."""
    collection = WalletTransaction.get_pymongo_collection()
    return await safe_aggregate(collection, pipeline)


class WalletService:
    @staticmethod
    async def compute_balance(user_id: str, wallet_id: str) -> float:
        """
        Computes the current balance of a wallet strictly from its transaction history.
        Balance = Initial Balance + SUM(Credits) - SUM(Debits)
        """
        wallet = await Wallet.get(wallet_id)
        if not wallet or str(wallet.user_id) != user_id:
            raise ValueError("Wallet not found or unauthorized")

        try:
            pipeline = [
                {"$match": {"wallet_id": wallet.id, "user_id": wallet.user_id}},
                {"$group": {
                    "_id": "$type",
                    "total": {"$sum": "$amount"}
                }}
            ]
            results = await _run_aggregation(pipeline)
        except Exception as e:
            logger.error("compute_balance aggregation failed: %s", e)
            return wallet.initial_balance

        total_credits = 0.0
        total_debits = 0.0

        for res in results:
            txn_type = res["_id"]
            if txn_type in (WalletTransactionType.CREDIT, WalletTransactionType.CREDIT.value):
                total_credits = res["total"]
            elif txn_type in (WalletTransactionType.DEBIT, WalletTransactionType.DEBIT.value):
                total_debits = res["total"]

        return wallet.initial_balance + total_credits - total_debits

    @staticmethod
    async def compute_monthly_stats(user_id: str, wallet_id: str, year: int, month: int) -> Dict[str, float]:
        """
        Computes the total income (credits) and spending (debits) for a specific month.
        """
        start_date = datetime(year, month, 1)
        if month == 12:
            end_date = datetime(year + 1, 1, 1)
        else:
            end_date = datetime(year, month + 1, 1)

        try:
            pipeline = [
                {"$match": {
                    "wallet_id": PydanticObjectId(wallet_id),
                    "user_id": PydanticObjectId(user_id),
                    "date": {"$gte": start_date, "$lt": end_date}
                }},
                {"$group": {
                    "_id": "$type",
                    "total": {"$sum": "$amount"}
                }}
            ]
            results = await _run_aggregation(pipeline)
        except Exception as e:
            logger.error("compute_monthly_stats aggregation failed: %s", e)
            return {"income": 0.0, "spent": 0.0}

        stats = {"income": 0.0, "spent": 0.0}
        for res in results:
            txn_type = res["_id"]
            if txn_type in (WalletTransactionType.CREDIT, WalletTransactionType.CREDIT.value):
                stats["income"] = res["total"]
            elif txn_type in (WalletTransactionType.DEBIT, WalletTransactionType.DEBIT.value):
                stats["spent"] = res["total"]

        return stats

    @staticmethod
    async def create_transaction(
        user_id: str, 
        wallet_id: str, 
        amount: float, 
        txn_type: WalletTransactionType, 
        source: WalletTransactionSource, 
        reference_id: Optional[str] = None,
        description: Optional[str] = None,
        date: Optional[datetime] = None,
    ) -> WalletTransaction:
        """Record money moving. ``date`` is when it happened: a backdated expense
        must count in its own month, not the month it was typed in."""
        wallet = await Wallet.get(wallet_id)
        if not wallet or str(wallet.user_id) != user_id:
            raise ValueError("Wallet not found or unauthorized")

        txn = WalletTransaction(
            wallet_id=wallet.id,
            user_id=wallet.user_id,
            amount=amount,
            type=txn_type,
            source=source,
            reference_id=PydanticObjectId(reference_id) if reference_id else None,
            description=description,
            date=date or datetime.now(timezone.utc)
        )
        await txn.insert()
        return txn

    @staticmethod
    async def get_30_day_history(user_id: str, wallet_id: str) -> List[Dict[str, Any]]:
        """Closing balance for each of the last 30 days, oldest first."""
        balance = await WalletService.compute_balance(user_id, wallet_id)
        today = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)
        start = today - timedelta(days=29)

        rows = await _run_aggregation([
            {"$match": {
                "wallet_id": PydanticObjectId(wallet_id),
                "user_id": PydanticObjectId(user_id),
                "date": {"$gte": start},
            }},
            {"$group": {
                "_id": {
                    "year": {"$year": "$date"},
                    "month": {"$month": "$date"},
                    "day": {"$dayOfMonth": "$date"},
                    "type": "$type",
                },
                "total": {"$sum": "$amount"},
            }},
        ])
        net_by_day: Dict[str, float] = {}
        for row in rows:
            key = f"{row['_id']['year']:04d}-{row['_id']['month']:02d}-{row['_id']['day']:02d}"
            sign = 1 if row["_id"]["type"] == WalletTransactionType.CREDIT.value else -1
            net_by_day[key] = net_by_day.get(key, 0.0) + sign * row["total"]

        # Walk back from today's balance, undoing each day's movement.
        history = []
        for offset in range(30):
            key = (today - timedelta(days=offset)).strftime("%Y-%m-%d")
            history.append({"date": key, "balance": round(balance, 2)})
            balance -= net_by_day.get(key, 0.0)
        history.reverse()
        return history
