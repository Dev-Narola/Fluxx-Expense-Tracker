"""Security audit trail: who changed something sensitive, when, and from where."""
from datetime import datetime, timezone
from typing import Any, Dict, Optional

from beanie import Document
from pydantic import Field
from pymongo import IndexModel

# Entries are kept for a year, then MongoDB's TTL monitor removes them.
AUDIT_RETENTION_SECONDS = 365 * 24 * 60 * 60


class AuditLog(Document):
    user_id: str
    action: str  # "wallet.adjust", "pin.set", "password.change", ...
    ip: Optional[str] = None
    user_agent: Optional[str] = None
    details: Dict[str, Any] = Field(default_factory=dict)
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    class Settings:
        name = "audit_logs"
        indexes = [
            [("user_id", 1), ("created_at", -1)],
            IndexModel([("created_at", 1)], expireAfterSeconds=AUDIT_RETENTION_SECONDS),
        ]
