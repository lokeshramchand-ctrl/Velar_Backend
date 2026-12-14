import logging
from typing import Any

from ai.ollama import OllamaClient, ollama
from ai.safety import NO_CONTEXT, PromptGuard, prompt_guard
from ai.vector_store import VectorStore, vector_store
from database.mongo import db
from models.schemas import BehaviorPattern

logger = logging.getLogger(__name__)

# A merchant this regular is a recurring payment, not a one-off.
_RECURRING_SCORE = 0.85

_SYSTEM_PROMPT = """
You are the Velar Transaction Intelligence Reasoning Engine.
Your ONLY purpose is to explain transaction categorizations or recommend financial insights based STRICTLY on the provided XML context.

RULES:
1. DO NOT act like a chatbot. Do not say "Hello", "Sure", or "I can help with that."
2. DO NOT hallucinate. If the context does not contain the answer, output: {"error": "Insufficient data to explain."}
3. ALWAYS output your response in valid JSON format matching this schema:
{
    "explanation": "Concise reasoning here...",
    "confidence_in_explanation": "HIGH|MEDIUM|LOW",
    "primary_data_source": "Merchant Name or ID"
}
"""


class ContextRetriever:
    """Step 1 of grounding: semantic search in Milvus picks the merchants, then
    their structured behaviour profiles are read from MongoDB."""

    def __init__(self, store: VectorStore) -> None:
        self._store = store

    async def fetch(self, query: str, top_k: int = 3) -> list[BehaviorPattern]:
        patterns = []
        for name in await self._store.similar_merchants(query, top_k):
            doc = await db.behavior_patterns.find_one({"merchant_name": name})
            if doc:
                doc["_id"] = str(doc["_id"])
                patterns.append(BehaviorPattern(**doc))
        return patterns


def render_context(patterns: list[BehaviorPattern]) -> str:
    """Retrieved profiles as strict XML; NO_CONTEXT when there is nothing to ground on."""
    if not patterns:
        return NO_CONTEXT
    return "\n".join(
        f'<MERCHANT_DATA ID="{i}">\n'
        f"    <NAME>{p.merchant_name}</NAME>\n"
        f"    <AVERAGE_AMOUNT>{p.avg_amount:.2f}</AVERAGE_AMOUNT>\n"
        f"    <STD_DEV>{p.std_dev:.2f}</STD_DEV>\n"
        f"    <PERIODICITY_SCORE>{p.periodicity_score:.2f}</PERIODICITY_SCORE>\n"
        f"    <PREFERRED_HOUR>{p.preferred_hour}:00</PREFERRED_HOUR>\n"
        f"</MERCHANT_DATA>"
        for i, p in enumerate(patterns, 1)
    )


class DeterministicExplainer:
    """The answer when the LLM is down or misbehaves: built only from the
    retrieved numbers, so it is as grounded as the LLM path."""

    def explain(self, patterns: list[BehaviorPattern]) -> dict[str, Any]:
        top = patterns[0]
        explanation = (
            f"{top.merchant_name} typically costs about {top.avg_amount:.2f} (std dev {top.std_dev:.2f}), "
            f"most often around {top.preferred_hour}:00, with a regularity score of {top.periodicity_score:.2f}."
        )
        if top.periodicity_score >= _RECURRING_SCORE:
            explanation += " Payments are regular enough to look like a recurring charge."
        return {
            "explanation": explanation,
            "confidence_in_explanation": "MEDIUM",
            "primary_data_source": top.merchant_name,
            "generated_by": "deterministic_fallback",
        }


class Explainer:
    """POST /v1/explain: retrieve -> (refuse without context) -> LLM -> validated
    answer, falling back to DeterministicExplainer on any LLM failure."""

    def __init__(
        self,
        retriever: ContextRetriever,
        llm: OllamaClient,
        guard: PromptGuard,
        fallback: DeterministicExplainer,
    ) -> None:
        self._retriever = retriever
        self._llm = llm
        self._guard = guard
        self._fallback = fallback

    async def explain(self, transaction_text: str, question: str) -> dict[str, Any]:
        patterns = await self._retriever.fetch(transaction_text)
        context = render_context(patterns)
        # The hallucination guarantee: no retrieved context, no LLM call.
        if context == NO_CONTEXT:
            return {"error": "No historical behavior found to explain this transaction."}

        prompt = (
            f"CONTEXT:\n{self._guard.delimit(self._guard.clean(context, 5000))}\n\n"
            f"USER QUERY: {self._guard.delimit(self._guard.clean(question, 2000))}\n\nOUTPUT STRICT JSON:"
        )
        try:
            answer = self._guard.parse_output(await self._llm.generate_json(_SYSTEM_PROMPT, prompt))
        except Exception:
            logger.warning("LLM explanation failed - answering deterministically.", exc_info=True)
            return self._fallback.explain(patterns)
        return {**answer, "generated_by": "llm"}


explainer = Explainer(ContextRetriever(vector_store), ollama, prompt_guard, DeterministicExplainer())
