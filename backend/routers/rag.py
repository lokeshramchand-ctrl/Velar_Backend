from fastapi import APIRouter, Depends, Request
from pydantic import BaseModel, Field

from ai.explainer import explainer
from core.jwt_auth import get_current_user
from core.rate_limiter import limiter

router = APIRouter(prefix="/v1", tags=["Explainability"], dependencies=[Depends(get_current_user)])


class ExplainRequest(BaseModel):
    transaction_text: str = Field(..., min_length=1, max_length=2000)
    target_question: str = Field(default="Why was this transaction categorized this way?", max_length=500)


@router.post("/explain")
# Each call costs an embedding plus an LLM generation: a resource-exhaustion vector, so tighter than the default.
@limiter.limit("20/minute;200/day")
async def explain_transaction(request: Request, payload: ExplainRequest):
    """Grounded explanation: answers only from retrieved merchant behaviour."""
    return {"query": payload.transaction_text, "result": await explainer.explain(payload.transaction_text, payload.target_question)}
