"""Shared fixtures. Database tests run on mongomock, so no real MongoDB is needed."""
from __future__ import annotations

import os
import sys

import pytest

# Make ``app.*`` importable when running ``pytest`` from Backend/.
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT not in sys.path:
    sys.path.insert(0, ROOT)


@pytest.fixture(autouse=True)
def _strip_creds(monkeypatch: pytest.MonkeyPatch) -> None:
    """Tests must never read real credentials, so accidental lookups fail loudly."""
    for var in (
        "MONGODB_URI",
        "JWT_SECRET_KEY",
        "TWILIO_AUTH_TOKEN",
        "FIREBASE_CREDENTIALS_JSON",
        "GOOGLE_CLOUD_VISION_KEY",
        "CLOUDINARY_API_SECRET",
        "CLOUDINARY_API_KEY",
        "SMTP_PASSWORD",
    ):
        monkeypatch.delenv(var, raising=False)


@pytest.fixture(autouse=True)
def _server_sms_available(monkeypatch: pytest.MonkeyPatch) -> None:
    """Ledger tests fake TwilioService.send_sms; behave as if Twilio were set up for every
    country. Tests of the "send from your phone" path switch this off themselves."""
    import app.routers.ledger as ledger

    monkeypatch.setattr(ledger, "server_can_text", lambda phone: True)


@pytest.fixture
async def db():
    """A fresh in-memory database with every collection registered."""
    from beanie import init_beanie
    from mongomock_motor import AsyncMongoMockClient

    from app.core.limiter import limiter
    from app.models import DOCUMENT_MODELS

    limiter.reset()
    await init_beanie(database=AsyncMongoMockClient(tz_aware=True)["flux_test"], document_models=DOCUMENT_MODELS)


@pytest.fixture
async def account(db):
    """A user with a default wallet and the seeded default categories."""
    from app.core.seeder import seed_default_categories
    from app.models import User, Wallet
    from app.utils.security import get_password_hash

    await seed_default_categories()
    user = User(
        email="a@example.com",
        name="Asha",
        password_hash=get_password_hash("secret@123"),
        pin_hash=get_password_hash("1234"),
        is_email_verified=True,
    )
    # Tests assert on delivery, so quiet hours must not defer anything.
    user.notification_preferences.quiet_hours_enabled = False
    await user.insert()
    wallet = Wallet(user_id=user.id, name="Main", is_default=True, initial_balance=10000.0)
    await wallet.insert()
    return user, wallet


@pytest.fixture
def pushes(monkeypatch):
    """Records every FCM push instead of sending it, so delivery tests can inspect them."""
    from app.services.fcm_service import FCMService

    sent = []

    async def fake_send(cls, tokens, title, body, data=None):
        sent.append({"tokens": tokens, "title": title, "body": body, "data": data})
        return {"success": len(tokens), "failed": 0, "stale_tokens": []}

    monkeypatch.setattr(FCMService, "send_notification", classmethod(fake_send))
    return sent


@pytest.fixture
def api(account):
    """An HTTP client on the full route table, logged in as the ``account`` user."""
    import httpx

    from app.main import create_app
    from app.utils.dependencies import get_current_user

    user, _ = account
    app = create_app()
    app.dependency_overrides[get_current_user] = lambda: user
    return httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app),
        base_url="http://test",
        headers={"True-Client-IP": "203.0.113.7", "User-Agent": "flux-test"},
    )
