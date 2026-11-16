"""Password rules, PIN lockout, OTP limits, and what auth responses may reveal."""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

import pytest

from app.core.limiter import limiter
from app.models import AuditLog, User
from app.utils.security import verify_password


class FakeRedis:
    def __init__(self):
        self.store = {}

    async def get(self, key):
        return self.store.get(key)

    async def setex(self, key, ttl, value):
        self.store[key] = value

    async def delete(self, *keys):
        for key in keys:
            self.store.pop(key, None)


@pytest.fixture
def redis(monkeypatch):
    from app.routers import auth as auth_router
    from app.services import otp_service

    fake = FakeRedis()

    async def get_fake():
        return fake

    monkeypatch.setattr(auth_router, "get_redis", get_fake)
    monkeypatch.setattr(otp_service, "get_redis", get_fake)
    return fake


# ── Passwords ───────────────────────────────────────────────────────────


@pytest.mark.parametrize(
    "password, problem",
    [("short1!", "8 characters"), ("noNumbers!", "number"), ("noSpecial123", "special")],
)
async def test_register_enforces_password_rule(api, redis, password, problem):
    r = await api.post(
        "/v1/auth/register", json={"email": "n@example.com", "name": "N", "password": password}
    )
    assert r.status_code == 422 and problem in r.text


async def test_new_password_cannot_reuse_the_last_three(api, account):
    user, _ = account

    async def change(current, new):
        limiter.reset()  # this test makes more attempts than the 5-a-minute limit allows
        return await api.post(
            "/v1/auth/change-password", json={"current_password": current, "new_password": new}
        )

    assert (await change("secret@123", "secret@123")).status_code == 400  # same as current
    assert (await change("secret@123", "second@123")).status_code == 200
    assert (await change("second@123", "secret@123")).status_code == 400  # previous one
    assert (await change("second@123", "third@1234")).status_code == 200
    assert (await change("third@1234", "fourth@123")).status_code == 200
    assert (await change("fourth@123", "secret@123")).status_code == 400  # still in the last 3
    assert (await change("fourth@123", "fifth@1234")).status_code == 200
    # "secret@123" has now fallen out of the history, so it's allowed again.
    assert (await change("fifth@1234", "secret@123")).status_code == 200
    assert len(user.password_history) == 3


async def test_reset_password_also_checks_history(api, account, redis):
    redis.store["otp:reset_password:a@example.com"] = "123456"
    r = await api.post(
        "/v1/auth/reset-password",
        json={"email": "a@example.com", "otp": "123456", "new_password": "secret@123"},
    )
    assert r.status_code == 400


# ── Responses must not leak secrets ─────────────────────────────────────


async def test_login_response_has_no_hashes(api, account, redis):
    r = await api.post("/v1/auth/login", json={"email": "a@example.com", "password": "secret@123"})
    assert r.status_code == 200, r.text
    text = r.text
    for secret_field in ("password_hash", "pin_hash", "password_history", "pin_failed_attempts"):
        assert secret_field not in text
    assert r.json()["user"]["has_pin"] is True


async def test_me_tells_the_app_about_its_pin_state(api, account):
    me = (await api.get("/v1/auth/me")).json()
    assert me["has_pin"] is True and me["pin_locked"] is False
    assert "pin_hash" not in me


# ── PIN ─────────────────────────────────────────────────────────────────


async def test_changing_pin_needs_the_current_pin(api, account):
    user, _ = account
    assert (await api.post("/v1/auth/setup-pin", json={"pin": "5678"})).status_code == 422
    r = await api.post("/v1/auth/setup-pin", json={"pin": "5678", "current_pin": "0000"})
    assert r.status_code == 401
    assert not verify_password("5678", user.pin_hash)

    r = await api.post("/v1/auth/setup-pin", json={"pin": "5678", "current_pin": "1234"})
    assert r.status_code == 200, r.text
    assert verify_password("5678", user.pin_hash)


async def test_first_pin_needs_no_current_pin(api, account):
    user, _ = account
    user.pin_hash = None
    r = await api.post("/v1/auth/setup-pin", json={"pin": "123456"})
    assert r.status_code == 200, r.text
    assert (await AuditLog.find_one({"action": "pin.set"})).details == {"first_time": True}


@pytest.mark.parametrize("pin", ["123", "12345", "abcd", "1234567"])
async def test_pin_format_is_validated(api, account, pin):
    account[0].pin_hash = None
    assert (await api.post("/v1/auth/setup-pin", json={"pin": pin})).status_code == 400


async def _expire_cooldown(user):
    user.pin_cooldown_until = datetime.now(timezone.utc) - timedelta(seconds=1)


async def test_pin_lockout_after_three_rounds_of_five(api, account):
    user, _ = account

    async def wrong():
        return await api.post("/v1/auth/verify-pin", json={"pin": "0000"})

    for round_number in range(1, 4):
        for attempt in range(1, 5):
            r = await wrong()
            assert r.status_code == 401, f"round {round_number} attempt {attempt}"
        r = await wrong()
        if round_number < 3:
            assert r.status_code == 429 and r.headers["retry-after"] == "30"
            # During the cooldown even the right PIN is refused.
            right = await api.post("/v1/auth/verify-pin", json={"pin": "1234"})
            assert right.status_code == 429
            await _expire_cooldown(user)

    assert r.status_code == 423
    assert user.pin_locked is True
    assert (await api.post("/v1/auth/verify-pin", json={"pin": "1234"})).status_code == 423
    assert await AuditLog.find_one({"action": "pin.locked"}) is not None


async def test_right_pin_clears_the_failed_count(api, account):
    user, _ = account
    for _ in range(3):
        await api.post("/v1/auth/verify-pin", json={"pin": "0000"})
    assert user.pin_failed_attempts == 3
    assert (await api.post("/v1/auth/verify-pin", json={"pin": "1234"})).status_code == 200
    assert user.pin_failed_attempts == 0


async def test_wrong_pins_on_wallet_adjust_count_towards_the_lockout(api, account):
    user, _ = account
    r = await api.put("/v1/wallet/adjust", json={"new_balance": 1, "pin": "0000", "reason": "x"})
    assert r.status_code == 401 and user.pin_failed_attempts == 1


async def test_locked_pin_is_reset_by_emailed_code(api, account, redis, monkeypatch):
    from app.services.otp_service import OTPService

    user, _ = account
    user.pin_locked = True
    user.pin_failed_attempts = 15

    async def no_email(cls, *args):
        return None

    monkeypatch.setattr(OTPService, "_send_otp_email", classmethod(no_email))
    assert (await api.post("/v1/auth/forgot-pin")).status_code == 200
    code = redis.store["otp:reset_pin:a@example.com"]

    bad = await api.post("/v1/auth/reset-pin", json={"otp": "000000", "pin": "9999"})
    assert bad.status_code == 400 and user.pin_locked is True

    r = await api.post("/v1/auth/reset-pin", json={"otp": code, "pin": "9999"})
    assert r.status_code == 200, r.text
    assert user.pin_locked is False and user.pin_failed_attempts == 0
    assert (await api.post("/v1/auth/verify-pin", json={"pin": "9999"})).status_code == 200


# ── OTP ─────────────────────────────────────────────────────────────────


async def test_otp_stops_working_after_five_wrong_guesses(account, redis):
    from app.services.otp_service import OTPService

    redis.store["otp:x:e"] = "123456"
    for _ in range(5):
        assert await OTPService.verify_otp("x", "e", "000000") is False
    assert await OTPService.verify_otp("x", "e", "123456") is False


async def test_otp_is_single_use(account, redis):
    from app.services.otp_service import OTPService

    redis.store["otp:x:e"] = "123456"
    assert await OTPService.verify_otp("x", "e", "123456") is True
    assert await OTPService.verify_otp("x", "e", "123456") is False


async def test_email_verification_takes_the_code_in_the_body(api, account, redis):
    user, _ = account
    user.is_email_verified = False
    await user.save()
    redis.store["otp:verify_email:a@example.com"] = "654321"

    r = await api.post("/v1/auth/verify-email", json={"email": "a@example.com", "otp": "654321"})
    assert r.status_code == 200 and "access_token" in r.json()

    in_url = await api.post("/v1/auth/verify-email", params={"email": "a@example.com", "otp": "1"})
    assert in_url.status_code == 422


async def test_resend_and_forgot_do_not_reveal_whether_an_email_exists(api, account, redis):
    for path in ("/v1/auth/resend-otp", "/v1/auth/forgot-password"):
        r = await api.post(path, json={"email": "nobody@example.com"})
        assert r.status_code == 200


async def test_failed_email_doesnt_trap_a_new_user(api, account, redis, monkeypatch):
    """Sign-up still succeeds so Resend can retry, and Resend reports the failure."""
    from app.services.otp_service import OTPService

    async def blocked(cls, *args):
        raise TimeoutError("port blocked")

    monkeypatch.setattr(OTPService, "_send_otp_email", classmethod(blocked))
    body = {"email": "new@example.com", "name": "New", "password": "strong@Pass1"}

    assert (await api.post("/v1/auth/register", json=body)).status_code == 201
    r = await api.post("/v1/auth/resend-otp", json={"email": "new@example.com"})
    assert r.status_code == 502 and "couldn't send" in r.text


# ── Google sign-in ──────────────────────────────────────────────────────


async def test_google_login_removes_a_password_set_by_someone_else(api, account, monkeypatch):
    from google.oauth2 import id_token as google_id_token

    attacker = User(email="v@example.com", name="Attacker", password_hash="attacker-hash")
    await attacker.insert()
    monkeypatch.setattr(
        google_id_token, "verify_oauth2_token",
        lambda *a, **k: {"email": "v@example.com", "name": "Victim"},
    )

    r = await api.post("/v1/auth/google/token", json={"id_token": "tok"})

    assert r.status_code == 200, r.text
    stored = await User.get(attacker.id)
    assert stored.password_hash is None and stored.is_email_verified is True
    assert "password_hash" not in r.text


# ── Rate limit and bad ids ──────────────────────────────────────────────


async def test_general_limit_is_100_a_minute_per_client(api, account):
    codes = [(await api.get("/v1/categories")).status_code for _ in range(101)]
    assert codes[:100] == [200] * 100 and codes[100] == 429


async def test_rate_limit_key_is_per_user_when_signed_in(account):
    from starlette.requests import Request

    from app.core.limiter import rate_limit_key
    from app.utils.jwt import create_access_token

    def request(headers):
        return Request({
            "type": "http",
            "headers": [(k.encode(), v.encode()) for k, v in headers.items()],
            "client": ("10.0.0.1", 1),
        })

    token = create_access_token(subject="u1")
    same_ip = {"true-client-ip": "1.1.1.1"}
    assert rate_limit_key(request({**same_ip, "authorization": f"Bearer {token}"})) == "user:u1"
    assert rate_limit_key(request(same_ip)) == "1.1.1.1"
    # A made-up token can't be used to dodge the IP limit.
    assert rate_limit_key(request({**same_ip, "authorization": "Bearer junk"})) == "1.1.1.1"


async def test_malformed_id_is_a_client_error_not_a_crash(api, account):
    r = await api.get("/v1/expenses/not-an-id")
    assert r.status_code == 422


def test_production_refuses_the_default_jwt_secret():
    from app.core.config import Settings

    with pytest.raises(ValueError, match="JWT_SECRET_KEY"):
        Settings(ENVIRONMENT="production", JWT_SECRET_KEY="jwt-secret-change-me")
    assert Settings(ENVIRONMENT="production", JWT_SECRET_KEY="a-real-secret").ENVIRONMENT == "production"
