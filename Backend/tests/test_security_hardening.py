"""Rate-limit client IP, audit log, PIN in body, and media purge on account deletion."""
from __future__ import annotations

import httpx
import pytest
from beanie import init_beanie
from fastapi import FastAPI
from mongomock_motor import AsyncMongoMockClient
from starlette.requests import Request

from app.core.limiter import client_ip, limiter
from app.models import (
    Contact, Expense, ExpenseCategory, HiddenCategory, IncomeEntry, LedgerEntry,
    Subscription, User, Wallet, WalletTransaction,
)
from app.models.audit_log import AuditLog
from app.models.device_token import DeviceToken
from app.models.notification import Notification
from app.services import cloudinary_service
from app.services.cloudinary_service import CloudinaryService
from app.utils.dependencies import get_current_user
from app.utils.security import get_password_hash, verify_password

CLIENT = {"True-Client-IP": "203.0.113.7", "User-Agent": "flux-test"}


def _request(headers: dict[str, str], peer: str = "10.0.0.1") -> Request:
    return Request({
        "type": "http",
        "headers": [(k.lower().encode(), v.encode()) for k, v in headers.items()],
        "client": (peer, 1234),
    })


def test_client_ip_prefers_cloudflare_headers_and_ignores_x_forwarded_for():
    assert client_ip(_request({"True-Client-IP": "1.1.1.1", "CF-Connecting-IP": "2.2.2.2"})) == "1.1.1.1"
    assert client_ip(_request({"CF-Connecting-IP": "2.2.2.2"})) == "2.2.2.2"
    # X-Forwarded-For's first entry is client-controlled on Render: never trusted.
    assert client_ip(_request({"X-Forwarded-For": "6.6.6.6"})) == "10.0.0.1"


@pytest.fixture
async def env(monkeypatch):
    limiter.reset()
    await init_beanie(
        database=AsyncMongoMockClient()["flux_security_test"],
        document_models=[
            User, Wallet, WalletTransaction, Expense, ExpenseCategory, HiddenCategory,
            Subscription, IncomeEntry, Contact, LedgerEntry, DeviceToken, Notification, AuditLog,
        ],
    )
    user = User(
        email="a@example.com", name="Asha",
        password_hash=get_password_hash("secret123"), pin_hash=get_password_hash("1234"),
    )
    await user.insert()
    wallet = Wallet(user_id=user.id, name="Cash", is_default=True, initial_balance=1000.0)
    await wallet.insert()

    purged = []

    async def fake_purge(cls, user_id):
        purged.append(user_id)

    monkeypatch.setattr(CloudinaryService, "delete_user_media", classmethod(fake_purge))

    from app.routers import auth, wallet as wallet_router

    app = FastAPI()
    app.state.limiter = limiter
    app.include_router(auth.router, prefix="/v1/auth")
    app.include_router(wallet_router.router, prefix="/v1/wallet")
    app.dependency_overrides[get_current_user] = lambda: user
    client = httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app), base_url="http://t", headers=CLIENT,
    )
    yield {"client": client, "user": user, "purged": purged}
    await client.aclose()


async def _actions(user_id) -> list[str]:
    return [a.action for a in await AuditLog.find({"user_id": str(user_id)}).to_list()]


async def test_pin_travels_in_body_and_changes_are_audited(env):
    client, user = env["client"], env["user"]

    r = await client.post("/v1/auth/setup-pin", json={"pin": "5678"})
    assert r.status_code == 200, r.text
    assert verify_password("5678", user.pin_hash)

    r = await client.post("/v1/auth/verify-pin", json={"pin": "5678"})
    assert r.status_code == 200, r.text
    r = await client.post("/v1/auth/verify-pin", json={"pin": "0000"})
    assert r.status_code == 401

    # Older app builds still send it as a query parameter.
    r = await client.post("/v1/auth/verify-pin", params={"pin": "5678"})
    assert r.status_code == 200, r.text
    r = await client.post("/v1/auth/setup-pin")
    assert r.status_code == 422

    entry = await AuditLog.find_one({"user_id": str(user.id), "action": "pin.set"})
    assert entry.ip == "203.0.113.7"
    assert entry.user_agent == "flux-test"
    assert entry.details == {"first_time": False}


async def test_wallet_adjust_password_and_profile_changes_are_audited(env):
    client, user = env["client"], env["user"]

    r = await client.put("/v1/wallet/adjust", json={"new_balance": 1500, "pin": "1234", "reason": "Cash found"})
    assert r.status_code == 200, r.text
    r = await client.post("/v1/auth/change-password", json={"current_password": "secret123", "new_password": "newpass123"})
    assert r.status_code == 200, r.text
    r = await client.put("/v1/auth/update-profile", json={"name": "Asha K", "phone": "9876543210"})
    assert r.status_code == 200, r.text

    assert await _actions(user.id) == ["wallet.adjust", "password.change", "profile.update"]
    adjust = await AuditLog.find_one({"action": "wallet.adjust"})
    assert adjust.details["previous_balance"] == 1000.0
    assert adjust.details["delta"] == 500.0
    profile = await AuditLog.find_one({"action": "profile.update"})
    assert profile.details == {"fields": ["name", "phone"]}  # names only, no values


async def test_account_deletion_purges_media_and_old_audit_entries(env):
    client, user = env["client"], env["user"]
    await client.post("/v1/auth/setup-pin", json={"pin": "5678"})
    assert await _actions(user.id) == ["pin.set"]

    r = await client.request("DELETE", "/v1/auth/account", json={"password": "secret123"})
    assert r.status_code == 200, r.text
    assert env["purged"] == [str(user.id)]
    assert await _actions(user.id) == ["account.delete"]


async def test_google_token_accepts_body(env, monkeypatch):
    from google.oauth2 import id_token as google_id_token

    seen = []

    def fake_verify(token, *_args, **_kwargs):
        seen.append(token)
        raise ValueError("stop here")

    monkeypatch.setattr(google_id_token, "verify_oauth2_token", fake_verify)
    await env["client"].post("/v1/auth/google/token", json={"id_token": "tok-body"})
    await env["client"].post("/v1/auth/google/token", params={"id_token": "tok-query"})
    assert seen == ["tok-body", "tok-query"]
    r = await env["client"].post("/v1/auth/google/token")
    assert r.status_code == 422


class _FakeCloudinaryApi:
    def __init__(self, partial_rounds=0, folder_assets=None):
        self.calls = []
        self._partial = partial_rounds
        self._assets = dict(folder_assets or {})

    def delete_resources_by_prefix(self, prefix, invalidate):
        self.calls.append(("prefix", prefix))
        self._partial -= 1
        return {"partial": self._partial >= 0}

    def resources_by_asset_folder(self, folder, max_results):
        return {"resources": [{"public_id": p} for p in self._assets.pop(folder, [])]}

    def delete_resources(self, public_ids, invalidate):
        self.calls.append(("ids", tuple(public_ids)))

    def delete_folder(self, folder):
        self.calls.append(("folder", folder))
        raise RuntimeError("Can't find folder")


async def test_delete_user_media_covers_every_folder_in_both_folder_modes(monkeypatch):
    api = _FakeCloudinaryApi(partial_rounds=1, folder_assets={"flux/expenses/u1": ["bill1", "bill2"]})
    monkeypatch.setattr(cloudinary_service.cloudinary, "api", api)
    monkeypatch.setattr(CloudinaryService, "_ensure_configured", classmethod(lambda cls: None))

    await CloudinaryService.delete_user_media("u1")

    prefixes = [c[1] for c in api.calls if c[0] == "prefix"]
    # First folder needed a second round (Cloudinary reported a partial delete).
    assert prefixes == [
        "flux/avatars/u1/", "flux/avatars/u1/", "flux/expenses/u1/", "flux/contacts/u1/",
    ]
    assert ("ids", ("bill1", "bill2")) in api.calls
    assert [c[1] for c in api.calls if c[0] == "folder"] == [
        "flux/avatars/u1", "flux/expenses/u1", "flux/contacts/u1",
    ]


async def test_delete_user_media_is_a_no_op_without_credentials():
    # conftest strips Cloudinary credentials, so configuration fails: must not raise.
    await CloudinaryService.delete_user_media("u1")
