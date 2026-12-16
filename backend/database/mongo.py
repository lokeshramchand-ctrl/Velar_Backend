import logging

from motor.motor_asyncio import AsyncIOMotorClient, AsyncIOMotorGridFSBucket

from core.config import settings

logger = logging.getLogger(__name__)

class MongoDB:
    client: AsyncIOMotorClient = None
    db = None

    @staticmethod
    def _validate_connection_uri(uri: str) -> None:
        if not uri:
            raise ValueError("MONGODB_URI is not configured")

        if not uri.startswith(("mongodb://", "mongodb+srv://")):
            raise ValueError("Invalid MONGODB_URI format. Must start with mongodb:// or mongodb+srv://")

        if uri.startswith("mongodb://") and "tls=true" not in uri and "@" not in uri:
            logger.warning(
                "MongoDB URI does not appear to enforce TLS or authentication. "
                "Production deployments must use mongodb+srv:// or include tls=true and credentials."
            )

        if "@" in uri:
            logger.info("MongoDB connection includes authentication credentials (TLS + Auth)")
        elif "mongodb+srv" in uri:
            logger.info("MongoDB connection uses mongodb+srv (TLS enforced, discovery required)")
        else:
            logger.warning("MongoDB connection may not have authentication - ensure TLS is enabled")

    @classmethod
    async def connect(cls, uri: str = None, db_name: str = None):
        logger.info("Connecting to MongoDB...")

        uri = uri or settings.MONGODB_URI
        db_name = db_name or settings.MONGODB_DB_NAME

        cls._validate_connection_uri(uri)

        client_options = {
            "serverSelectionTimeoutMS": settings.MONGODB_SERVER_SELECTION_TIMEOUT_MS,
            "connectTimeoutMS": settings.MONGODB_CONNECT_TIMEOUT_MS,
            "maxPoolSize": settings.MONGODB_MAX_POOL_SIZE,
        }
        if settings.MONGODB_REQUIRE_TLS:
            client_options["tls"] = True
            client_options["tlsInsecure"] = not settings.MONGODB_VALIDATE_TLS_CERTIFICATE

        cls.client = AsyncIOMotorClient(uri, **client_options)
        cls.db = cls.client[db_name]

        cls.users = cls.db.get_collection("users")
        cls.refresh_tokens = cls.db.get_collection("refresh_tokens")
        cls.statements = cls.db.get_collection("statements")
        cls.jobs = cls.db.get_collection("jobs")
        cls.transactions = cls.db.get_collection("transactions")
        cls.behavior_patterns = cls.db.get_collection("behavior_patterns")

        cls.gridfs_bucket = AsyncIOMotorGridFSBucket(cls.db, bucket_name="statement_pdfs")

        logger.info(f"MongoDB connected to {uri}/{db_name}")

    @classmethod
    async def ensure_indexes(cls):
        try:
            await cls.users.create_index("email", unique=True, background=True)
            await cls.refresh_tokens.create_index("token_hash", unique=True, background=True)
            await cls.refresh_tokens.create_index("user_id", background=True)
            await cls.refresh_tokens.create_index("expires_at", expireAfterSeconds=0, background=True)

            await cls.behavior_patterns.create_index("merchant_name", unique=True, background=True)
            await cls.transactions.create_index([("user_id", 1), ("timestamp", -1)], background=True)
            await cls.transactions.create_index("merchant", background=True)
            await cls.transactions.create_index("statement_id", background=True)
            await cls.transactions.create_index(
                [("user_id", 1), ("reference_number", 1)],
                unique=True,
                background=True,
                partialFilterExpression={"reference_number": {"$exists": True}},
            )

            await cls.statements.create_index("user_id", background=True)
            await cls.statements.create_index([("user_id", 1), ("processing_status", 1)], background=True)
            await cls.statements.create_index("processing_status", background=True)
            await cls.jobs.create_index("user_id", background=True)
            await cls.jobs.create_index("resource_id", background=True)
            await cls.jobs.create_index("status", background=True)

            logger.info("MongoDB indexes ensured.")
        except Exception:
            logger.warning("Failed to ensure one or more MongoDB indexes - continuing without them.", exc_info=True)

    @classmethod
    async def disconnect(cls):
        if cls.client:
            logger.info("Closing MongoDB connection...")
            cls.client.close()
            logger.info("MongoDB disconnected.")

db = MongoDB()
