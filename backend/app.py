import asyncio
import logging
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from ai.ollama import ollama
from ai.vector_store import vector_store
from core.config import settings
from core.error_handlers import register_exception_handlers
from core.middleware import (
    BodySizeLimitMiddleware,
    HTTPSEnforcementMiddleware,
    RequestIDMiddleware,
    SecurityHeadersMiddleware,
)
from core.rate_limiter import setup_rate_limiting
from core.security import validate_api_key
from database.mongo import db
from routers import admin, auth, jobs, rag, statements, users
from statements.statement_service import statement_service

logging.basicConfig(
    level=getattr(logging, settings.LOG_LEVEL.upper(), logging.INFO),
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    await db.connect(uri=settings.MONGODB_URI, db_name=settings.MONGODB_DB_NAME)
    await db.ensure_indexes()
    await statement_service.fail_interrupted_jobs()

    await asyncio.to_thread(vector_store.connect, 3, 2.0)
    reconnect = None
    if not vector_store.connected:
        logger.warning("Milvus unreachable at startup; retrying in the background.")
        reconnect = asyncio.create_task(vector_store.reconnect_until_connected())

    yield

    if reconnect:
        reconnect.cancel()
    vector_store.disconnect()
    await ollama.close()
    await db.disconnect()


app = FastAPI(
    title="Velar",
    description="Parses Google Pay statements into categorized transactions, anomaly signals and grounded explanations.",
    version="1.0.0",
    lifespan=lifespan,
)

register_exception_handlers(app)
setup_rate_limiting(app)

if settings.ENFORCE_HTTPS and settings.ENVIRONMENT != "development":
    app.add_middleware(HTTPSEnforcementMiddleware, enabled_for_environment=settings.ENVIRONMENT)
app.add_middleware(SecurityHeadersMiddleware)
app.add_middleware(BodySizeLimitMiddleware, max_bytes=settings.MAX_REQUEST_BODY_BYTES)
app.add_middleware(RequestIDMiddleware)
if settings.CORS_ORIGINS:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

for router in (auth.router, users.router, statements.router, jobs.router, rag.router, admin.router):
    app.include_router(router, dependencies=[Depends(validate_api_key)])


async def _dependency_status() -> dict[str, str]:
    try:
        await db.client.admin.command("ping")
        mongo = "connected"
    except Exception:
        logger.exception("MongoDB ping failed")
        mongo = "error"
    return {
        "mongodb": mongo,
        "milvus": "connected" if vector_store.connected else "disconnected",
        "ollama": "connected" if await ollama.is_healthy() else "error",
    }


@app.get("/live", tags=["System"])
async def liveness():
    return {"status": "alive"}


@app.get("/ready", tags=["System"])
async def readiness():
    try:
        await db.client.admin.command("ping")
        ready = True
    except Exception:
        logger.exception("MongoDB ping failed")
        ready = False
    return JSONResponse(status_code=200 if ready else 503, content={"status": "ready" if ready else "not_ready"})


@app.get("/health", tags=["System"])
async def health_check():
    services = await _dependency_status()
    return {"status": "healthy" if all(v == "connected" for v in services.values()) else "degraded", "services": services}


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("app:app", host="0.0.0.0", port=8000, reload=(settings.ENVIRONMENT == "development"))  # noqa: S104
