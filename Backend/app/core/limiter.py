from slowapi import Limiter
from slowapi.util import get_remote_address
from starlette.requests import Request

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


limiter = Limiter(key_func=client_ip)
