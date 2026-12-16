import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from core.middleware import request_id_ctx
from core.request_context import note_denial, security_event

logger = logging.getLogger(__name__)


def _request_id(request: Request) -> str:
    return request.scope.get("state", {}).get("request_id") or request_id_ctx.get()


def register_exception_handlers(app: FastAPI) -> None:

    @app.exception_handler(StarletteHTTPException)
    async def http_exception_handler(request: Request, exc: StarletteHTTPException):
        request_id = _request_id(request)
        if exc.status_code in (401, 403, 429):
            note_denial(request, exc.status_code)
        elif exc.status_code >= 500:
            security_event(request, "server_error", logging.ERROR, status=exc.status_code)
        return JSONResponse(
            status_code=exc.status_code,
            content={"error": {"detail": exc.detail, "request_id": request_id}},
            headers=getattr(exc, "headers", None),
        )

    @app.exception_handler(RequestValidationError)
    async def validation_exception_handler(request: Request, exc: RequestValidationError):
        request_id = _request_id(request)
        errors = [
            {"loc": err.get("loc"), "msg": err.get("msg"), "type": err.get("type")}
            for err in exc.errors()
        ]
        return JSONResponse(
            status_code=422,
            content={"error": {"detail": "Request validation failed.", "errors": errors, "request_id": request_id}},
        )

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(request: Request, exc: Exception):
        request_id = _request_id(request)
        logger.exception(
            "Unhandled exception on %s %s [request_id=%s]",
            request.method, request.url.path, request_id,
        )
        return JSONResponse(
            status_code=500,
            content={
                "error": {
                    "detail": "An unexpected error occurred. Contact support with this request_id.",
                    "request_id": request_id,
                }
            },
        )
