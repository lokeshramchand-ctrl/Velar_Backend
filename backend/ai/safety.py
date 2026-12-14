import json
import logging
import re
from typing import Any

from pydantic import BaseModel, Field, ValidationError, field_validator

logger = logging.getLogger(__name__)

NO_CONTEXT = "NO_CONTEXT_AVAILABLE"


class ExplanationOutput(BaseModel):
    """The only shape an LLM answer may take before it reaches a client."""

    explanation: str = Field(..., min_length=1, max_length=2000)
    confidence_in_explanation: str
    primary_data_source: str = Field(..., max_length=500)

    @field_validator("confidence_in_explanation")
    @classmethod
    def _normalize_confidence(cls, v: str) -> str:
        v = v.upper()
        return v if v in ("HIGH", "MEDIUM", "LOW") else "LOW"


class PromptGuard:
    """Filters prompt-injection attempts out of anything that reaches the model
    (the user's question *and* retrieved context, which carries merchant names
    taken from uploaded PDFs) and rejects model output that is not the expected
    schema."""

    # Bounded gaps (not `.*`) keep the filter from swallowing a whole paragraph.
    _INJECTION = re.compile(
        r"ignore.{0,40}previous.{0,40}instructions"
        r"|forget.{0,40}your.{0,40}instructions"
        r"|system.{0,20}prompt"
        r"|you.{0,20}are.{0,20}now"
        r"|act as.{0,40}instead"
        r"|new.{0,20}instructions",
        re.IGNORECASE,
    )
    _SUSPICIOUS_KEYS = ("execute", "eval", "exec", "import", "__code__", "command")

    def clean(self, text: str, max_length: int) -> str:
        text = text[:max_length].replace("```", "")
        text, hits = self._INJECTION.subn("[FILTERED]", text)
        if hits:
            logger.warning("Filtered %d prompt-injection pattern(s) from LLM input", hits)
        return re.sub(r"\n{3,}", "\n\n", text)

    @staticmethod
    def delimit(text: str) -> str:
        return f"---\n{text}\n---"

    def parse_output(self, raw: str) -> dict[str, Any]:
        """Raises ValueError unless `raw` is a safe, schema-valid explanation."""
        try:
            data = json.loads(raw)
        except json.JSONDecodeError as e:
            raise ValueError("LLM returned invalid JSON") from e
        if not isinstance(data, dict) or any(s in k.lower() for k in data for s in self._SUSPICIOUS_KEYS):
            raise ValueError("LLM output contains unexpected keys")
        try:
            return ExplanationOutput(**data).model_dump()
        except ValidationError as e:
            raise ValueError("LLM output does not match the explanation schema") from e


prompt_guard = PromptGuard()
