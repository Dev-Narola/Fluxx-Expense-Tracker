from slowapi import Limiter
from slowapi.util import get_remote_address
from starlette.requests import Request

from app.core.config import settings
from app.utils.jwt import decode_token

# Set by Cloudflare, which fronts Render, and overwritten on every request,
# so a client can't spoof them. X-Forwarded-For is deliberately not used:
# Render appends to it, so its first entry is whatever the client sent.
_CLIENT_IP_HEADERS = ("true-client-ip", "cf-connecting-ip")


def client_ip(request: Request) -> str:
    """The caller's real IP, for rate limiting and audit logs.

    Without this every request on Render appears to come from the proxy,
    so all users would share one rate-limit bucket.
    """
    for header in _CLIENT_IP_HEADERS:
        value = request.headers.get(header, "").strip()
        if value:
            return value
    return get_remote_address(request)


def rate_limit_key(request: Request) -> str:
    """Per user when signed in, per IP otherwise.

    Indian mobile carriers put many customers behind one IP, so counting signed-in
    traffic by IP would make strangers use up each other's limit.
    """
    scheme, _, token = request.headers.get("authorization", "").partition(" ")
    if scheme.lower() == "bearer" and token:
        payload = decode_token(token)
        if payload and payload.get("sub"):
            return f"user:{payload['sub']}"
    return client_ip(request)


# shortcut: counters live in this process, so this needs revisiting past one worker.
limiter = Limiter(key_func=rate_limit_key, application_limits=[settings.RATE_LIMIT_GENERAL])
