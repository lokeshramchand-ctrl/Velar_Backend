import json
import logging
from typing import Any

from ai.ollama import OllamaClient, ollama
from models.schemas import InsightItem, InsightSeverity, StatementAnalytics

logger = logging.getLogger(__name__)

# Below this fractional change in a recurring payment's estimated monthly
# cost, it's noise (rounding, a slightly different billing date) rather than
# a real price change worth surfacing.
_RECURRING_CHANGE_THRESHOLD = 0.10


class StatementInsightGenerator:
    """Summarizes a statement's already-computed analytics into short
    observations. The LLM only ever sees those analytics JSON figures, never
    raw rows, and is told not to invent numbers; when it is unavailable the
    same observations are computed deterministically."""

    def __init__(self, llm: OllamaClient) -> None:
        self._llm = llm

    system_prompt = """
You are the Velar Financial Insights Engine.
Your ONLY purpose is to turn a user's already-computed statement analytics into brief, natural-language financial observations.

RULES:
1. Use ONLY the numbers provided in the CONTEXT. Never invent a figure, merchant, or category that isn't present there.
2. Do not act like a chatbot. No greetings, no filler.
3. If the context has nothing insight-worthy for a category (e.g. no recurring payments detected), simply omit that kind of insight - do not fabricate one.
4. ALWAYS output a JSON array, where each element matches exactly:
{"type": "<short_snake_case_type>", "message": "<one concise sentence>", "severity": "INFO|POSITIVE|WARNING"}
5. Output ONLY the JSON array - no surrounding prose, no markdown fences.
"""

    async def generate(
        self,
        analytics: StatementAnalytics,
        previous_analytics: StatementAnalytics | None = None,
    ) -> list[InsightItem]:
        # daily_trend is one row per day - by far the bulk of the payload, and
        # nothing an insight sentence needs, so it only slows a CPU-bound model.
        exclude = {"generated_at", "daily_trend"}
        context: dict[str, Any] = {"current_statement": analytics.model_dump(exclude=exclude)}
        if previous_analytics is not None:
            context["previous_statement"] = previous_analytics.model_dump(exclude=exclude)

        prompt = f"CONTEXT:\n{json.dumps(context, default=str)}\n\nGenerate the insights JSON array now."

        try:
            # Background job, and a CPU-only Ollama routinely needs well over 30s here.
            raw_items = json.loads(await self._llm.generate_json(self.system_prompt, prompt, timeout=180.0))
        except Exception:
            logger.warning("Statement insight generation failed - using computed insights instead.", exc_info=True)
            base_insights = self._computed_insights(analytics)
        else:
            base_insights = self._to_insight_items(raw_items) or self._computed_insights(analytics)

        # Always appended, regardless of whether the LLM or the deterministic
        # fallback produced base_insights above: this is a direct diff of two
        # already-persisted numbers, never something an LLM invents, so the
        # grounding guarantee holds even when base_insights came from Ollama.
        return base_insights + self._recurring_change_insights(previous_analytics, analytics)

    @staticmethod
    def _recurring_change_insights(
        previous: StatementAnalytics | None, current: StatementAnalytics
    ) -> list[InsightItem]:
        """Diffs this statement's recurring payments against the previous
        completed statement's (see statements/statement_service.py for how
        `previous` is fetched). A merchant that newly crosses the recurring
        threshold, or whose estimated monthly cost moves by more than
        _RECURRING_CHANGE_THRESHOLD, becomes a signal - every figure here is
        read straight off StatementAnalytics.recurring_payments, never
        invented."""
        if previous is None:
            return []

        previous_by_merchant = {r.merchant: r for r in previous.recurring_payments}
        items: list[InsightItem] = []
        for current_item in current.recurring_payments:
            prior = previous_by_merchant.get(current_item.merchant)
            if prior is None:
                items.append(InsightItem(
                    type="new_recurring",
                    message=(
                        f"{current_item.merchant} looks like a new recurring payment: "
                        f"₹{current_item.estimated_monthly_cost:,.0f}."
                    ),
                    severity=InsightSeverity.INFO,
                ))
                continue

            if prior.estimated_monthly_cost <= 0:
                continue
            change = (current_item.estimated_monthly_cost - prior.estimated_monthly_cost) / prior.estimated_monthly_cost
            if abs(change) < _RECURRING_CHANGE_THRESHOLD:
                continue

            direction = "increased" if change > 0 else "decreased"
            items.append(InsightItem(
                type="recurring_change",
                message=(
                    f"Your {current_item.merchant} payment {direction} from "
                    f"₹{prior.estimated_monthly_cost:,.0f} to ₹{current_item.estimated_monthly_cost:,.0f} "
                    f"({change * 100:+.0f}%)."
                ),
                severity=InsightSeverity.WARNING if change > 0 else InsightSeverity.POSITIVE,
            ))
        return items

    @staticmethod
    def _computed_insights(analytics: StatementAnalytics) -> list[InsightItem]:
        """Deterministic observations read straight off the analytics, for
        when the LLM is unavailable or returns nothing usable. Same grounding
        rule as the prompt: every figure here is one already persisted."""
        items: list[InsightItem] = []
        spend = analytics.total_spend
        if spend > 0:
            spending = [
                c for c in analytics.category_breakdown if c.category not in ("Income", "Uncategorized")
            ]
            if spending:
                top = max(spending, key=lambda c: c.total_amount)
                share = round(top.total_amount / spend * 100)
                items.append(InsightItem(
                    type="top_category",
                    message=f"{top.category} was your biggest known category at ₹{top.total_amount:,.0f} ({share}% of spending).",
                    severity=InsightSeverity.INFO,
                ))
        if analytics.top_merchants:
            m = analytics.top_merchants[0]
            items.append(InsightItem(
                type="top_merchant",
                message=f"You paid {m.merchant} the most: ₹{m.total_amount:,.0f} across {m.count} payments.",
                severity=InsightSeverity.INFO,
            ))
        if analytics.recurring_payments:
            n = len(analytics.recurring_payments)
            items.append(InsightItem(
                type="recurring_payments",
                message=f"{n} recurring {'payment' if n == 1 else 'payments'} detected this period.",
                severity=InsightSeverity.INFO,
            ))
        if analytics.total_income or spend:
            if analytics.net >= 0:
                items.append(InsightItem(
                    type="net_flow",
                    message=f"More came in than went out: net +₹{analytics.net:,.0f} this period.",
                    severity=InsightSeverity.POSITIVE,
                ))
            else:
                items.append(InsightItem(
                    type="net_flow",
                    message=f"You spent ₹{-analytics.net:,.0f} more than came in this period.",
                    severity=InsightSeverity.WARNING,
                ))
        return items

    @staticmethod
    def _to_insight_items(raw_items: Any) -> list[InsightItem]:
        # format: "json" makes Ollama emit a JSON object, so the requested
        # array usually arrives wrapped, e.g. {"insights": [...]}.
        if isinstance(raw_items, dict):
            raw_items = next((v for v in raw_items.values() if isinstance(v, list)), [raw_items])
        if not isinstance(raw_items, list):
            return []

        items = []
        for raw in raw_items:
            try:
                items.append(InsightItem(**raw))
            except Exception:
                logger.warning("Discarding malformed insight item from LLM output: %r", raw)
        return items


statement_insight_generator = StatementInsightGenerator(ollama)
