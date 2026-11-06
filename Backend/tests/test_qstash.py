"""End-to-end checks for the QStash path: publish request shape, JWT
signature verification, and dispatch through ``/internal/tasks/*``."""
from __future__ import annotations

import base64
import hashlib
import json
import time

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from jose import jwt

APP_URL = "https://flux-api.example.com"
KEY = "sig_current_test_key"


def _sign(body: bytes, path: str, key: str = KEY, **overrides) -> str:
    now = int(time.time())
    claims = {
        "iss": "Upstash",
        "sub": f"{APP_URL}{path}",
        "exp": now + 300,
        "nbf": now - 5,
        "iat": now,
        "jti": "msg_test",
        "body": base64.urlsafe_b64encode(hashlib.sha256(body).digest()).decode().rstrip("="),
    }
    claims.update(overrides)
    return jwt.encode(claims, key, algorithm="HS256")


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setenv("APP_URL", APP_URL)
    monkeypatch.setenv("QSTASH_CURRENT_SIGNING_KEY", KEY)
    monkeypatch.delenv("QSTASH_NEXT_SIGNING_KEY", raising=False)
    from app.routers import internal

    app = FastAPI()
    app.include_router(internal.router)
    return TestClient(app, base_url=APP_URL)


def test_periodic_task_accepts_empty_body(client, monkeypatch):
    from app.routers import internal

    async def fake(_payload):
        return {"processed": 0}

    monkeypatch.setitem(internal._TASK_REGISTRY, "process_subscriptions", fake)

    path = "/internal/tasks/process_subscriptions"
    r = client.post(path, content=b"", headers={"Upstash-Signature": _sign(b"", path)})
    assert r.status_code == 200, r.text


@pytest.mark.parametrize(
    "mutate",
    [
        lambda body, path: _sign(body, path, key="wrong-key"),
        lambda body, path: _sign(b"tampered", path),
        lambda body, path: _sign(body, "/internal/tasks/other"),
        lambda body, path: _sign(body, path, iss="Evil"),
        lambda body, path: _sign(body, path, exp=int(time.time()) - 60),
        lambda body, path: hashlib.sha256(body).hexdigest(),  # old raw-HMAC format
    ],
)
def test_bad_signatures_rejected(client, mutate):
    body = b"{}"
    path = "/internal/tasks/process_subscriptions"
    r = client.post(path, content=body, headers={"Upstash-Signature": mutate(body, path)})
    assert r.status_code == 401


def test_next_signing_key_accepted_during_rotation(client, monkeypatch):
    from app.routers import internal

    async def fake(_payload):
        return {}

    monkeypatch.setitem(internal._TASK_REGISTRY, "process_subscriptions", fake)
    monkeypatch.setenv("QSTASH_NEXT_SIGNING_KEY", "next-key")
    body = b"{}"
    path = "/internal/tasks/process_subscriptions"
    r = client.post(path, content=body, headers={"Upstash-Signature": _sign(body, path, key="next-key")})
    assert r.status_code == 200
