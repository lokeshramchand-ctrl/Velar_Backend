import logging

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse
from limits import parse as parse_limit
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address

from core.config import settings

logger = logging.getLogger(__name__)


def user_or_ip(request: Request) -> str:
    """Signed-in callers are limited per account, so rotating IPs doesn't buy
    a scraper more requests and users sharing one NAT don't share a budget.
    Everyone else (auth routes, app updates) is limited per IP. The token's
    signature is checked, so a forged `sub` can't mint fresh budgets."""
    from core.jwt_auth import decode_access_token  # jwt_auth's imports lead back here

    auth = request.headers.get("authorization", "")
    if auth[:7].lower() == "bearer ":
        try:
            return f"user:{decode_access_token(auth[7:])['sub']}"
        except (HTTPException, KeyError):
            pass
    return get_remote_address(request)


# In-memory counters: correct because the app runs as one process per database
# (ARCHITECTURE.md). Running replicas would need a shared storage_uri here.
limiter = Limiter(key_func=user_or_ip)

_API_CALL_LIMIT = parse_limit(settings.RATE_LIMIT_API_CALLS)
_UNLIMITED_PATHS = {"/live", "/ready", "/health", "/metrics"}


class GlobalRateLimitMiddleware:
    """Every caller gets RATE_LIMIT_API_CALLS across all routes combined, on
    top of the tighter per-route @limiter.limit budgets. This is what stops
    bulk scraping. slowapi's own middleware can't do it here: it only sees
    top-level routes, and FastAPI keeps included routers as lazy entries."""

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http" or scope["path"] in _UNLIMITED_PATHS:
            await self.app(scope, receive, send)
            return

        request = Request(scope)
        try:
            allowed = limiter.limiter.hit(_API_CALL_LIMIT, "api", user_or_ip(request))
        except Exception:  # fail open: a limiter fault must not turn into a 500 on every route
            logger.exception("Global rate limit check failed")
            allowed = True

        if not allowed:
            from core.request_context import note_denial  # imports this module

            note_denial(request, 429)
            response = JSONResponse(
                status_code=429,
                content={"error": {"detail": "Too many requests. Slow down and try again shortly."}},
                headers={"Retry-After": "60"},
            )
            await response(scope, receive, send)
            return

        await self.app(scope, receive, send)


def _logged_rate_limit_handler(request: Request, exc: RateLimitExceeded):
    from core.request_context import note_denial  # imports this module

    note_denial(request, 429)
    return _rate_limit_exceeded_handler(request, exc)


def setup_rate_limiting(app: FastAPI):
    app.state.limiter = limiter
    app.add_exception_handler(RateLimitExceeded, _logged_rate_limit_handler)
    app.add_middleware(GlobalRateLimitMiddleware)
