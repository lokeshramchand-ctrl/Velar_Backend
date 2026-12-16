import asyncio
import hashlib
import logging
from datetime import UTC, datetime

from fastapi import APIRouter, HTTPException, status
from pymongo.errors import DuplicateKeyError

from core.jwt_auth import create_access_token, generate_refresh_token
from core.security import DUMMY_PASSWORD_HASH, hash_password, verify_password
from models.schemas import (
    LoginRequest,
    LogoutRequest,
    RefreshRequest,
    RegisterRequest,
    TokenResponse,
    UserPublic,
    UserRole,
)
from repositories.refresh_token_repository import refresh_token_repo
from repositories.user_repository import user_repo

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/auth", tags=["Authentication"])


def _hash_refresh_token(raw_token: str) -> str:
    return hashlib.sha256(raw_token.encode()).hexdigest()


async def _hash(password: str) -> str:
    return await asyncio.to_thread(hash_password, password)


def _scopes_for(user) -> list[str]:
    scopes = ["user"]
    if user.role == UserRole.ADMIN:
        scopes.append("admin")
    return scopes


async def _issue_token_pair(user_id: str, scopes: list[str]) -> TokenResponse:
    access_token, expires_in = create_access_token(user_id, scopes=scopes)
    refresh_token, refresh_expires_at = generate_refresh_token()
    await refresh_token_repo.store(user_id, _hash_refresh_token(refresh_token), refresh_expires_at)
    return TokenResponse(access_token=access_token, refresh_token=refresh_token, expires_in=expires_in)


@router.post("/register", response_model=UserPublic, status_code=status.HTTP_201_CREATED)
async def register(payload: RegisterRequest):
    if await user_repo.get_by_email(payload.email) is not None:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email is already registered")

    hashed = await _hash(payload.password)
    try:
        user = await user_repo.create_user(email=payload.email, hashed_password=hashed)
    except DuplicateKeyError as e:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email is already registered") from e
    return user.to_public()


@router.post("/login", response_model=TokenResponse)
async def login(payload: LoginRequest):
    user = await user_repo.get_by_email(payload.email)
    password_ok = await asyncio.to_thread(
        verify_password, payload.password, user.hashed_password if user else DUMMY_PASSWORD_HASH
    )
    if user is None or not password_ok:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")
    if not user.is_active:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Account is disabled")
    return await _issue_token_pair(user.id, _scopes_for(user))


@router.post("/refresh", response_model=TokenResponse)
async def refresh(payload: RefreshRequest):
    token_hash = _hash_refresh_token(payload.refresh_token)
    stored = await refresh_token_repo.get_by_hash(token_hash)
    if stored is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token")

    if stored.get("revoked_at") is not None:
        await refresh_token_repo.revoke_all_for_user(stored["user_id"])
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token")

    expires_at = stored["expires_at"]
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=UTC)
    if expires_at < datetime.now(UTC):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Refresh token has expired")

    user = await user_repo.get_by_id(stored["user_id"])
    if user is None or not user.is_active:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token")

    if not await refresh_token_repo.revoke(token_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token")
    return await _issue_token_pair(user.id, _scopes_for(user))


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(payload: LogoutRequest):
    await refresh_token_repo.revoke(_hash_refresh_token(payload.refresh_token))
