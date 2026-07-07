"""
Tests for the runtime ad config endpoint.

Verifies that:
  * ``show_ads`` reflects the global kill-switch (settings.ADS_ENABLED).
  * Empty env vars fall back to Google's official sample IDs so dev
    works without any AdMob account.
  * Real IDs from env vars take precedence over fallback values.
"""
from __future__ import annotations

import pytest
from fastapi.testclient import TestClient


def _client():
    """Build a TestClient that doesn't trigger app startup side-effects."""
    # We bypass the lifespan by importing the FastAPI instance with a
    # short-circuit lifespan handler. Simpler: just import the router
    # directly via FastAPI and use ``TestClient`` against it.
    from fastapi import FastAPI
    from app.routers.config import router

    app = FastAPI()
    app.include_router(router)
    return TestClient(app)


def test_ads_endpoint_uses_real_ids_when_set(monkeypatch):
    """
    When production env vars are populated, the response must use them,
    not the fallback.
    """
    from app.core import config as cfg
    from app.routers import config as config_router

    fake_settings = cfg.Settings(
        ADS_ENABLED=True,
        ADMOB_ANDROID_BANNER_ID="ca-app-pub-1234567890/1111111111",
        ADMOB_IOS_BANNER_ID="ca-app-pub-1234567890/2222222222",
    )
    # The router imported ``settings`` at module load — patch where it's used.
    monkeypatch.setattr(config_router, "settings", fake_settings)

    client = _client()
    response = client.get("/v1/config/ads")
    assert response.status_code == 200
    payload = response.json()

    assert payload["show_ads"] is True
    assert payload["android_banner_id"] == "ca-app-pub-1234567890/1111111111"
    assert payload["ios_banner_id"] == "ca-app-pub-1234567890/2222222222"


def test_ads_endpoint_falls_back_when_unset(monkeypatch):
    """
    Dev / staging / unconfigured prod should still serve a working ID —
    Google's official sample — so the integration test path is exercise-
    able without leaking test traffic into a real AdMob account.
    """
    from app.core import config as cfg
    from app.routers import config as config_router

    fake_settings = cfg.Settings(ADS_ENABLED=False)
    # Clear any inherited env vars so the fallbacks dominate.
    for field in (
        "ADMOB_ANDROID_BANNER_ID",
        "ADMOB_IOS_BANNER_ID",
        "ADMOB_ANDROID_INTERSTITIAL_ID",
        "ADMOB_IOS_INTERSTITIAL_ID",
    ):
        setattr(fake_settings, field, "")

    monkeypatch.setattr(config_router, "settings", fake_settings)

    client = _client()
    response = client.get("/v1/config/ads")
    payload = response.json()

    # show_ads is the kill-switch — when False the client should NOT show.
    assert payload["show_ads"] is False

    # Banner IDs should still be the sample ones so dev can click-test.
    assert payload["android_banner_id"].startswith("ca-app-pub-3940256099942544/")
    assert payload["ios_banner_id"].startswith("ca-app-pub-3940256099942544/")


def test_ads_endpoint_response_shape():
    """
    Pin the response shape — adding new fields is fine, removing /
    renaming existing ones is a breaking change for the mobile client.
    """
    client = _client()
    payload = client.get("/v1/config/ads").json()

    assert set(payload) >= {
        "show_ads",
        "android_banner_id",
        "android_interstitial_id",
        "android_rewarded_id",
        "ios_banner_id",
        "ios_interstitial_id",
        "ios_rewarded_id",
    }
    # show_ads must always be a bool.
    assert isinstance(payload["show_ads"], bool)
