from fastapi import APIRouter, Depends

from core.jwt_auth import get_current_user
from models.schemas import User, UserPublic

router = APIRouter(prefix="/users", tags=["Users"])


@router.get("/me", response_model=UserPublic)
async def get_me(current_user: User = Depends(get_current_user)):
    return current_user.to_public()

