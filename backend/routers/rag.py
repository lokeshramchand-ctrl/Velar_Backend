from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field

from ai.explainer import explainer
from core.jwt_auth import get_current_user

router = APIRouter(prefix="/v1", tags=["Explainability"], dependencies=[Depends(get_current_user)])


class ExplainRequest(BaseModel):
    transaction_text: str = Field(..., min_length=1, max_length=2000)
    target_question: str = Field(default="Why was this transaction categorized this way?", max_length=500)


@router.post("/explain")
async def explain_transaction(payload: ExplainRequest):
    return {"query": payload.transaction_text, "result": await explainer.explain(payload.transaction_text, payload.target_question)}
