import asyncio
import hashlib
import logging
from datetime import UTC, datetime

from fastapi import APIRouter, HTTPException, Request, status
from limits import parse as parse_limit
from pymongo.errors import DuplicateKeyError

from core.config import settings
from core.jwt_auth import create_access_token, generate_refresh_token
from core.rate_limiter import limiter
from core.request_context import get_client_ip, security_event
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

# Purely about token lifecycle (register/login/refresh/logout) - "who is the
# currently authenticated user" lives at GET/PATCH /users/me
# (routers/users.py) instead, a more RESTful home for profile access than an
# auth/token router.
router = APIRouter(prefix="/auth", tags=["Authentication"])


_LOGIN_FAILURE_LIMIT = parse_limit(settings.LOGIN_FAILURE_LIMIT)
_LOGIN_FAILURE_LIMIT_ANY_IP = parse_limit(settings.LOGIN_FAILURE_LIMIT_ANY_IP)


def _hash_refresh_token(raw_token: str) -> str:
    return hashlib.sha256(raw_token.encode()).hexdigest()


def _login_failure_key(email: str) -> str:
    # Hashed so raw addresses never land in limiter keys or logs.
    return hashlib.sha256(email.encode()).hexdigest()


def _login_failure_buckets(email: str, request: Request):
    """(limit, key) pairs. The strict budget is per (email, IP), so someone
    hammering a victim's address only locks out their own IP; the looser
    per-email one still caps a guessing run spread across many IPs."""
    key = _login_failure_key(email)
    return [
        (_LOGIN_FAILURE_LIMIT, f"{key}:{get_client_ip(request)}"),
        (_LOGIN_FAILURE_LIMIT_ANY_IP, key),
    ]


async def _login_budget_ok(buckets) -> bool:
    for limit, key in buckets:
        if not await asyncio.to_thread(limiter.limiter.test, limit, "login-failure", key):
            return False
    return True


async def _hash(password: str) -> str:
    # Argon2 is deliberately CPU-heavy - keep it off the event loop.
    return await asyncio.to_thread(hash_password, password)


def _scopes_for(user) -> list[str]:
    """Every authenticated user gets "user"; role == admin (routers/admin.py's
    role-management endpoint, or scripts/create_admin.py for the first one)
    additionally gets "admin" - checked by core.jwt_auth.require_scope on
    every /admin/* route. Recomputed fresh on every login *and* refresh
    (not just login) so a role change takes effect the next time the
    client's access token is renewed, without needing to force a re-login."""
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
@limiter.limit("5/minute;20/day")
async def register(request: Request, payload: RegisterRequest):
    """Creates an account. Gated by the client API key like every router; no JWT exists yet."""
    existing = await user_repo.get_by_email(payload.email)
    if existing is not None:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email is already registered")

    hashed = await _hash(payload.password)
    try:
        user = await user_repo.create_user(email=payload.email, hashed_password=hashed)
    except DuplicateKeyError as e:
        # The pre-check above is the fast common-case path; the unique index
        # on users.email is what actually closes the race between two
        # concurrent registrations for the same address.
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email is already registered") from e

    security_event(request, "register", user_id=user.id)
    return user.to_public()


@router.post("/login", response_model=TokenResponse)
@limiter.limit("10/minute")
async def login(request: Request, payload: LoginRequest):
    # The per-IP limit above can't stop a password-guessing run spread over
    # many IPs; this per-email budget can. Counted for unknown emails too, so
    # hitting it reveals nothing about whether an account exists.
    failure_key = _login_failure_key(payload.email)
    buckets = _login_failure_buckets(payload.email, request)
    if not await _login_budget_ok(buckets):
        security_event(request, "login_locked", logging.WARNING, account=failure_key[:16])
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many failed sign-in attempts. Try again later.",
        )

    user = await user_repo.get_by_email(payload.email)

    # Verify against a real hash even when no user was found, so response
    # timing doesn't reveal whether the email is registered (a hasher call
    # takes measurably longer than skipping straight to the 401).
    password_ok = await asyncio.to_thread(
        verify_password, payload.password, user.hashed_password if user else DUMMY_PASSWORD_HASH
    )

    if user is None or not password_ok:
        for limit, key in buckets:
            await asyncio.to_thread(limiter.limiter.hit, limit, "login-failure", key)
        security_event(request, "login_failed", logging.WARNING, account=failure_key[:16], known_user=user is not None)
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")

    # A correct login clears only this IP's budget; the any-IP ceiling keeps counting.
    strict_limit, strict_key = buckets[0]
    await asyncio.to_thread(limiter.limiter.clear, strict_limit, "login-failure", strict_key)

    if not user.is_active:
        security_event(request, "login_disabled_account", logging.WARNING, user_id=user.id)
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Account is disabled")

    security_event(request, "login_success", user_id=user.id)
    return await _issue_token_pair(user.id, _scopes_for(user))


@router.post("/refresh", response_model=TokenResponse)
@limiter.limit("20/minute")
async def refresh(request: Request, payload: RefreshRequest):
    token_hash = _hash_refresh_token(payload.refresh_token)
    stored = await refresh_token_repo.get_by_hash(token_hash)

    if stored is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token")

    if stored.get("revoked_at") is not None:
        # Reuse of an already-rotated (or already-logged-out) refresh token
        # is a strong signal of token theft - burn every session this user
        # currently has, not just the one being replayed.
        security_event(request, "refresh_token_reuse", logging.CRITICAL, user_id=stored["user_id"])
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

    # Rotation: the presented token is single-use. The revoke is atomic, so
    # of two concurrent refreshes with the same token exactly one wins; the
    # loser gets a 401 rather than a second live token family.
    if not await refresh_token_repo.revoke(token_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token")

    return await _issue_token_pair(user.id, _scopes_for(user))


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
@limiter.limit("20/minute")
async def logout(request: Request, payload: LogoutRequest):
    """Revokes the presented refresh token, ending that session. Idempotent
    (revoking an unknown or already-revoked token is a silent no-op) and
    deliberately doesn't require a still-valid access token - a client whose
    access token already expired must still be able to log out."""
    await refresh_token_repo.revoke(_hash_refresh_token(payload.refresh_token))
