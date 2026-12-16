import logging
import uuid
from contextvars import ContextVar

from fastapi import HTTPException
from fastapi.responses import JSONResponse

logger = logging.getLogger(__name__)

request_id_ctx: ContextVar[str] = ContextVar("request_id", default="-")


class RequestIDMiddleware:

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        headers = dict(scope.get("headers") or [])
        request_id = headers.get(b"x-request-id", b"").decode() or str(uuid.uuid4())
        scope.setdefault("state", {})
        scope["state"]["request_id"] = request_id
        token = request_id_ctx.set(request_id)

        async def send_with_header(message):
            if message["type"] == "http.response.start":
                message.setdefault("headers", [])
                message["headers"].append((b"x-request-id", request_id.encode()))
            await send(message)

        try:
            await self.app(scope, receive, send_with_header)
        finally:
            request_id_ctx.reset(token)


class SecurityHeadersMiddleware:

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        async def send_with_headers(message):
            if message["type"] == "http.response.start":
                headers = message.setdefault("headers", [])
                headers.extend([
                    (b"x-content-type-options", b"nosniff"),
                    (b"x-frame-options", b"DENY"),
                    (b"x-xss-protection", b"1; mode=block"),
                    (b"referrer-policy", b"no-referrer"),
                    (b"permissions-policy", b"geolocation=(), microphone=(), camera=(), payment=()"),
                    (b"cross-origin-resource-policy", b"same-origin"),
                    (b"strict-transport-security", b"max-age=31536000; includeSubDomains; preload"),
                    (b"cache-control", b"no-store, no-cache, must-revalidate, private"),
                ])
            await send(message)

        await self.app(scope, receive, send_with_headers)


class BodySizeLimitMiddleware:

    def __init__(self, app, max_bytes: int):
        self.app = app
        self.max_bytes = max_bytes

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        headers = dict(scope.get("headers") or [])
        content_length = headers.get(b"content-length")
        if content_length is not None:
            try:
                if int(content_length) > self.max_bytes:
                    response = JSONResponse(
                        status_code=413,
                        content={"error": "payload_too_large", "detail": "Request body exceeds the maximum allowed size."},
                    )
                    await response(scope, receive, send)
                    return
            except ValueError:
                pass

        total_received = 0

        async def limited_receive():
            nonlocal total_received
            message = await receive()
            if message["type"] == "http.request":
                total_received += len(message.get("body", b""))
                if total_received > self.max_bytes:
                    raise HTTPException(status_code=413, detail="Request body exceeds the maximum allowed size.")
            return message

        await self.app(scope, limited_receive, send)


class HTTPSEnforcementMiddleware:

    def __init__(self, app, enabled_for_environment: str = "production"):
        self.app = app
        self.enabled_for_environment = enabled_for_environment

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        scheme = scope.get("scheme", "http")
        client = scope.get("client", ("unknown", 0))
        client_host = client[0] if client else "unknown"

        path = scope.get("path", "")
        is_health_check = path in ["/live", "/ready", "/health", "/metrics"]

        is_https = scheme == "https"
        is_localhost = client_host in ["127.0.0.1", "localhost", "::1"]

        if not is_https and not is_localhost and not is_health_check:
            logging.getLogger("velar.security").warning(
                "security_event=https_required ip=%s path=%s", client_host, path
            )
            response = JSONResponse(
                status_code=400,
                content={
                    "error": "https_required",
                    "detail": "This API requires HTTPS. Use https:// instead of http://",
                },
            )
            await response(scope, receive, send)
            return

        await self.app(scope, receive, send)
