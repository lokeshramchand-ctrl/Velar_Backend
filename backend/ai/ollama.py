import asyncio
import logging

import httpx

from core.config import settings

logger = logging.getLogger(__name__)


class OllamaClient:
    """The one place that talks to Ollama: host discovery, generation and
    embeddings share a single connection pool. The host is resolved on first
    use rather than at import, so an unreachable Ollama degrades the features
    that need it instead of stopping the app from starting."""

    def __init__(self) -> None:
        self._host: str | None = None
        self._http = httpx.AsyncClient()

    async def close(self) -> None:
        await self._http.aclose()

    async def host(self) -> str:
        if self._host is None:
            self._host = settings.OLLAMA_URI or await asyncio.to_thread(self._first_healthy_host)
        return self._host

    @staticmethod
    def _first_healthy_host() -> str:
        hosts = settings.ollama_hosts_list
        if not hosts:
            raise RuntimeError("Set OLLAMA_URI or OLLAMA_HOSTS.")
        with httpx.Client(timeout=2.0) as client:
            for host in hosts:
                try:
                    if client.get(host).status_code == 200:
                        return host
                except httpx.RequestError as e:
                    logger.warning("Ollama host unreachable: %s (%s)", host, e)
        raise RuntimeError("No OLLAMA_HOSTS passed the health check.")

    async def is_healthy(self) -> bool:
        try:
            return (await self._http.get(await self.host(), timeout=2.0)).status_code == 200
        except Exception:
            logger.exception("Ollama health check failed")
            return False

    async def generate_json(self, system: str, prompt: str, timeout: float = 30.0) -> str:
        """Returns the raw JSON text the model produced (`format: json`)."""
        response = await self._http.post(
            f"{await self.host()}/api/generate",
            json={"model": settings.LLM_MODEL, "system": system, "prompt": prompt, "stream": False, "format": "json"},
            timeout=timeout,
        )
        response.raise_for_status()
        return response.json()["response"]

    async def embed(self, text: str) -> list[float]:
        response = await self._http.post(
            f"{await self.host()}/api/embeddings",
            json={"model": settings.EMBED_MODEL, "prompt": text},
            timeout=15.0,
        )
        response.raise_for_status()
        return response.json()["embedding"]


ollama = OllamaClient()
