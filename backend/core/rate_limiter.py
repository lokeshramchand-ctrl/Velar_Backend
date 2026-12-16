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
    from core.jwt_auth import decode_access_token

    auth = request.headers.get("authorization", "")
    if auth[:7].lower() == "bearer ":
        try:
            return f"user:{decode_access_token(auth[7:])['sub']}"
        except (HTTPException, KeyError):
            pass
    return get_remote_address(request)


limiter = Limiter(key_func=user_or_ip)

_API_CALL_LIMIT = parse_limit(settings.RATE_LIMIT_API_CALLS)
_UNLIMITED_PATHS = {"/live", "/ready", "/health", "/metrics"}


class GlobalRateLimitMiddleware:

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http" or scope["path"] in _UNLIMITED_PATHS:
            await self.app(scope, receive, send)
            return

        request = Request(scope)
        try:
            allowed = limiter.limiter.hit(_API_CALL_LIMIT, "api", user_or_ip(request))
        except Exception:
            logger.exception("Global rate limit check failed")
            allowed = True

        if not allowed:
            from core.request_context import note_denial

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
    from core.request_context import note_denial

    note_denial(request, 429)
    return _rate_limit_exceeded_handler(request, exc)


def setup_rate_limiting(app: FastAPI):
    app.state.limiter = limiter
    app.add_exception_handler(RateLimitExceeded, _logged_rate_limit_handler)
    app.add_middleware(GlobalRateLimitMiddleware)
