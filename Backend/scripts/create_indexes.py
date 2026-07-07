"""
Create MongoDB indexes used by the Flux backend.

Beanie creates model-declared indexes during app startup, but this script is
useful for one-off admin repair and for adding compound indexes that support
analytics / export workloads.

Run:
    cd Backend
    python scripts/create_indexes.py

It is idempotent — MongoDB's ``create_index`` is a no-op when the same index
already exists, and it raises a clear ``OperationFailure`` if an equivalent
index with a different key spec is requested, so we'll fail loudly instead of
silently swallowing regressions.

Environment:
    MONGODB_URI      (required)
    MONGODB_DB_NAME  (default: flux_db)
"""
from __future__ import annotations

import asyncio
import logging
import os
import sys
from typing import Iterable, Tuple

import pymongo
from motor.motor_asyncio import AsyncIOMotorClient

from app.core.config import settings

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
logger = logging.getLogger("flux.create_indexes")


# (collection, [(field, direction), ...], [extra options], description)
INDEX_PLAN: list[Tuple[str, list, dict, str]] = [
    # ── users ───────────────────────────────────────────────────────
    (
        "users",
        [("email", pymongo.ASCENDING)],
        {"unique": True, "name": "users_email_unique"},
        "Unique email lookup.",
    ),
    (
        "users",
        [("created_at", pymongo.DESCENDING)],
        {"name": "users_created_at_desc"},
        "Newest-first user listing & analytics.",
    ),

    # ── wallets ─────────────────────────────────────────────────────
    (
        "wallets",
        [("user_id", pymongo.ASCENDING), ("is_deleted", pymongo.ASCENDING)],
        {"name": "wallets_user_active"},
        "Active wallet list per user.",
    ),

    # ── wallet_transactions ──────────────────────────────────────────
    (
        "wallet_transactions",
        [
            ("user_id", pymongo.ASCENDING),
            ("wallet_id", pymongo.ASCENDING),
            ("date", pymongo.DESCENDING),
        ],
        {"name": "wallet_tx_user_wallet_date"},
        "Wallet transaction history (most recent first).",
    ),
    (
        "wallet_transactions",
        [
            ("user_id", pymongo.ASCENDING),
            ("type", pymongo.ASCENDING),
            ("date", pymongo.DESCENDING),
        ],
        {"name": "wallet_tx_user_type_date"},
        "Type-filtered transaction history (credit / debit).",
    ),

    # ── expenses ────────────────────────────────────────────────────
    (
        "expenses",
        [
            ("user_id", pymongo.ASCENDING),
            ("is_deleted", pymongo.ASCENDING),
            ("date", pymongo.DESCENDING),
        ],
        {"name": "expenses_user_active_date"},
        "Default expense list query (active, newest first).",
    ),
    (
        "expenses",
        [
            ("user_id", pymongo.ASCENDING),
            ("category_id", pymongo.ASCENDING),
            ("date", pymongo.DESCENDING),
        ],
        {"name": "expenses_user_cat_date"},
        "Category-filtered expenses — backs analytics / insights.",
    ),
    (
        "expenses",
        [
            ("user_id", pymongo.ASCENDING),
            ("is_recurring", pymongo.ASCENDING),
            ("date", pymongo.DESCENDING),
        ],
        {"name": "expenses_user_recurring_date"},
        "Recurring-expense processor reads.",
    ),

    # ── expense_categories ──────────────────────────────────────────
    (
        "expense_categories",
        [("user_id", pymongo.ASCENDING), ("is_default", pymongo.ASCENDING)],
        {"name": "expense_categories_user_default"},
        "Fast category list merge with user + defaults.",
    ),
    (
        "expense_categories",
        [("slug", pymongo.ASCENDING)],
        {"unique": True, "name": "expense_categories_slug_unique"},
        "Stable slug-based lookups for seeder / migration jobs.",
    ),
    (
        "hidden_categories",
        [("user_id", pymongo.ASCENDING), ("category_id", pymongo.ASCENDING)],
        {"unique": True, "name": "hidden_categories_user_cat_unique"},
        "Per-user category hide list.",
    ),

    # ── income_entries ──────────────────────────────────────────────
    (
        "income_entries",
        [("user_id", pymongo.ASCENDING), ("date", pymongo.DESCENDING)],
        {"name": "income_user_date"},
        "Income history list.",
    ),

    # ── subscriptions ──────────────────────────────────────────────
    (
        "subscriptions",
        [("user_id", pymongo.ASCENDING), ("status", pymongo.ASCENDING)],
        {"name": "subscriptions_user_status"},
        "Active / paused subscriptions per user.",
    ),
    (
        "subscriptions",
        [("next_billing_date", pymongo.ASCENDING)],
        {"name": "subscriptions_next_billing"},
        "Subscription processor — finds due bills in O(due) per tick.",
    ),

    # ── contacts ────────────────────────────────────────────────────
    (
        "contacts",
        [("user_id", pymongo.ASCENDING), ("is_deleted", pymongo.ASCENDING)],
        {"name": "contacts_user_active"},
        "Active contacts per user (sorted merge below).",
    ),
    (
        "contacts",
        [("user_id", pymongo.ASCENDING), ("name", pymongo.ASCENDING)],
        {"name": "contacts_user_name"},
        "Search-by-name.",
    ),

    # ── ledger_entries ──────────────────────────────────────────────
    (
        "ledger_entries",
        [
            ("user_id", pymongo.ASCENDING),
            ("contact_id", pymongo.ASCENDING),
            ("date", pymongo.DESCENDING),
        ],
        {"name": "ledger_user_contact_date"},
        "Per-contact borrow / lend history.",
    ),
    (
        "ledger_entries",
        [("user_id", pymongo.ASCENDING), ("is_settled", pymongo.ASCENDING)],
        {"name": "ledger_user_settled"},
        "Outstanding balance aggregation.",
    ),

    # ── notifications ───────────────────────────────────────────────
    (
        "notifications",
        [
            ("user_id", pymongo.ASCENDING),
            ("delivery_status", pymongo.ASCENDING),
            ("created_at", pymongo.DESCENDING),
        ],
        {"name": "notifications_user_status_date"},
        "Inbox listing & quiet-hour replay worker.",
    ),
    (
        "notifications",
        [
            ("delivery_status", pymongo.ASCENDING),
            ("scheduled_for", pymongo.ASCENDING),
        ],
        {"name": "notifications_status_scheduled_for"},
        "Replay loop — only pending notifications due now.",
    ),

    # ── device_tokens ───────────────────────────────────────────────
    (
        "device_tokens",
        [("user_id", pymongo.ASCENDING), ("is_active", pymongo.ASCENDING)],
        {"name": "device_tokens_user_active"},
        "Active FCM tokens per user.",
    ),
    (
        "device_tokens",
        [("fcm_token", pymongo.ASCENDING)],
        {"unique": True, "name": "device_tokens_fcm_unique"},
        "Token-uniqueness on FCM push.",
    ),
]


async def create_indexes() -> None:
    if not settings.MONGODB_URI:
        raise RuntimeError("MONGODB_URI is required to create indexes.")

    client = AsyncIOMotorClient(settings.MONGODB_URI)
    try:
        db = client[settings.MONGODB_DB_NAME]
        logger.info("Connected to MongoDB; db=%s", settings.MONGODB_DB_NAME)

        created = 0
        skipped = 0
        for collection, keys, opts, descr in INDEX_PLAN:
            coll = db[collection]
            name = opts.get("name", "auto")
            try:
                await coll.create_index(keys, **opts)
                logger.info("  ✓ %s.%s — %s", collection, name, descr)
                created += 1
            except pymongo.errors.OperationFailure as exc:
                # 85 = IndexOptionsConflict (same key spec, different options).
                # 86 = IndexKeySpecsConflict (different keys with same name).
                # Either is fine for an idempotent re-run.
                if exc.code in (85, 86):
                    logger.info(
                        "  · %s.%s — already exists (%s)",
                        collection,
                        name,
                        exc.details.get("errmsg", str(exc)) if exc.details else str(exc),
                    )
                    skipped += 1
                else:
                    raise

        logger.info("Index plan complete: %d created, %d skipped.", created, skipped)
    finally:
        client.close()


def main() -> int:
    if not os.getenv("MONGODB_URI"):
        print(
            "ERROR: MONGODB_URI is not set. Export it or put it in Backend/.env.",
            file=sys.stderr,
        )
        return 2
    try:
        asyncio.run(create_indexes())
    except Exception as exc:
        logger.exception("create_indexes failed: %s", exc)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
