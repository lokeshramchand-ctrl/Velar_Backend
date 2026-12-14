import asyncio
import logging
import time

from pymilvus import DataType, MilvusClient

from ai.ollama import OllamaClient, ollama
from core.config import settings

logger = logging.getLogger(__name__)

COLLECTION = "behavior_vectors"
VECTOR_DIM = 768


class VectorStore:
    """Milvus holds one embedding per merchant behaviour profile. Milvus is
    optional by design: while it is unreachable every method degrades to
    "nothing found" so statement processing and /v1/explain keep answering.
    pymilvus is a blocking client, so every call is pushed to a worker thread."""

    def __init__(self, embedder: OllamaClient) -> None:
        self._embedder = embedder
        self.client: MilvusClient | None = None

    @property
    def connected(self) -> bool:
        return self.client is not None

    def connect(self, retries: int = 5, delay: float = 3.0) -> None:
        for attempt in range(1, retries + 1):
            try:
                self.client = MilvusClient(uri=settings.MILVUS_URI, secure=False)
                self._ensure_collection()
                return
            except Exception as e:
                self.client = None
                logger.warning("Milvus not ready (attempt %d/%d): %s", attempt, retries, e)
                if attempt < retries:
                    time.sleep(delay)

    def disconnect(self) -> None:
        if self.client:
            self.client.close()
            self.client = None

    def _ensure_collection(self) -> None:
        if not self.client.has_collection(COLLECTION):
            schema = self.client.create_schema(auto_id=False, enable_dynamic_field=False)
            schema.add_field("id", DataType.VARCHAR, is_primary=True, max_length=255)
            schema.add_field("merchant_name", DataType.VARCHAR, max_length=255)
            schema.add_field("embedding", DataType.FLOAT_VECTOR, dim=VECTOR_DIM)
            index = self.client.prepare_index_params()
            index.add_index(
                field_name="embedding", index_type="HNSW", metric_type="COSINE", params={"M": 8, "efConstruction": 200}
            )
            self.client.create_collection(COLLECTION, schema=schema, index_params=index)
        self.client.load_collection(COLLECTION)

    async def reconnect_until_connected(self, interval: float = 15.0) -> None:
        """Background task: a Milvus that starts slower than the API must not
        leave this process reporting "disconnected" until someone restarts it."""
        while not self.connected:
            await asyncio.sleep(interval)
            await asyncio.to_thread(self.connect, 1, 0)

    async def upsert(self, pattern_id: str, merchant_name: str, text: str) -> None:
        vector = await self._embedder.embed(text)
        row = {"id": pattern_id, "merchant_name": merchant_name, "embedding": vector}
        await asyncio.to_thread(self.client.upsert, COLLECTION, [row])

    async def similar_merchants(self, text: str, top_k: int = 3) -> list[str]:
        """Merchant names whose behaviour profile is closest to `text`."""
        if not self.connected:
            return []
        try:
            vector = await self._embedder.embed(text)
            hits = await asyncio.to_thread(
                self.client.search,
                collection_name=COLLECTION,
                data=[vector],
                limit=top_k,
                output_fields=["merchant_name"],
                search_params={"metric_type": "COSINE", "params": {"ef": 64}},
            )
        except Exception:
            logger.exception("Vector search failed")
            return []
        return [hit["entity"]["merchant_name"] for hit in (hits[0] if hits else [])]


vector_store = VectorStore(ollama)
