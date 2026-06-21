"""
Production middleware: security headers and request tracing.
"""
import uuid
import logging

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response

logger = logging.getLogger(__name__)


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    """
    Adds HTTP security headers to every response.
    - X-Content-Type-Options: prevents MIME-sniffing attacks
    - X-Frame-Options: blocks clickjacking via iframes
    - Strict-Transport-Security: forces HTTPS for 1 year
    - X-XSS-Protection: legacy XSS filter for older browsers
    - Referrer-Policy: limits referrer data leakage
    """

    async def dispatch(self, request: Request, call_next) -> Response:
        response = await call_next(request)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        # HSTS: tell browsers to only use HTTPS for 1 year, including subdomains
        response.headers["Strict-Transport-Security"] = (
            "max-age=31536000; includeSubDomains"
        )
        response.headers["X-XSS-Protection"] = "1; mode=block"
        response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
        return response


class RequestIDMiddleware(BaseHTTPMiddleware):
    """
    Injects a unique X-Request-ID into every request/response cycle.
    Enables log correlation: every log line for a request shares the same ID,
    making it trivial to trace a single request across structured logs.
    """

    async def dispatch(self, request: Request, call_next) -> Response:
        # Use client-provided ID if present (for distributed tracing), else generate
        request_id = request.headers.get("X-Request-ID", str(uuid.uuid4()))
        request.state.request_id = request_id

        response = await call_next(request)
        # Echo the request ID back so the client can correlate
        response.headers["X-Request-ID"] = request_id
        return response
