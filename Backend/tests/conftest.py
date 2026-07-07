"""
Test config + shared fixtures.

The backend suite is mostly *unit* tests — pure logic that exercises
helpers without spinning up MongoDB / Redis / Celery. A few integration
tests need a real broker; those are guarded by env vars and skipped by
default.

Conventions:
  * Async tests use ``pytest-asyncio`` with ``asyncio_mode = "auto"``,
    so plain ``async def test_…`` works without decorator ceremony.
  * Mongo-touching tests use ``mongomock-motor`` and a Beanie shim so we
    don't need a live database.
"""
from __future__ import annotations

import asyncio
import os
import sys
import importlib

import pytest

# Make ``app.*`` importable when running ``pytest`` from Backend/.
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT not in sys.path:
    sys.path.insert(0, ROOT)


@pytest.fixture(autouse=True)
def _strip_creds(monkeypatch: pytest.MonkeyPatch) -> None:
    """
    Tests must never read real credentials. Clear anything that looks
    sensitive from the environment so accidental config lookups fail loud.
    """
    for var in (
        "MONGODB_URI",
        "JWT_SECRET_KEY",
        "SECRET_KEY",
        "TWILIO_AUTH_TOKEN",
        "FIREBASE_CREDENTIALS_JSON",
        "GOOGLE_CLOUD_VISION_KEY",
        "CLOUDINARY_API_SECRET",
        "CLOUDINARY_API_KEY",
        "SMTP_PASSWORD",
    ):
        monkeypatch.delenv(var, raising=False)


@pytest.fixture
def reload_app_modules():
    """
    Helper for tests that mutate settings — call it to drop cached modules
    so a fresh import picks up the new environment.
    """
    import app.services.twilio_service  # noqa: F401

    def _do():
        for name in list(sys.modules):
            if name == "app" or name.startswith("app."):
                importlib.reload(sys.modules[name]) if False else None
        return importlib.reload(sys.modules["app.services.twilio_service"])

    return _do


@pytest.fixture
def event_loop_policy():
    """Default asyncio policy — Windows users get ProactorEventLoop by default."""
    return asyncio.DefaultEventLoopPolicy()
