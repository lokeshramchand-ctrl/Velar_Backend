from datetime import UTC, datetime
from typing import Any

from database.mongo import db


class RefreshTokenRepository:
    """Stores only a SHA-256 hash of each refresh token, never the token
    itself, so a leaked database dump can't be replayed as a session. A fast
    hash is fine here: the token is 384 bits of `secrets.token_urlsafe`
    entropy and must support a plain equality lookup on every refresh."""

    async def store(self, user_id: str, token_hash: str, expires_at: datetime) -> None:
        await db.refresh_tokens.insert_one({
            "user_id": user_id,
            "token_hash": token_hash,
            "expires_at": expires_at,
            "created_at": datetime.now(UTC),
            "revoked_at": None,
        })

    async def get_by_hash(self, token_hash: str) -> dict[str, Any] | None:
        return await db.refresh_tokens.find_one({"token_hash": token_hash})

    async def revoke(self, token_hash: str) -> bool:
        """Idempotent. Returns True only for the one call that actually
        revoked the token, which is what makes refresh rotation atomic."""
        result = await db.refresh_tokens.update_one(
            {"token_hash": token_hash, "revoked_at": None},
            {"$set": {"revoked_at": datetime.now(UTC)}},
        )
        return result.modified_count == 1

    async def revoke_all_for_user(self, user_id: str) -> None:
        """Burns every live session; used when a rotated token is replayed."""
        await db.refresh_tokens.update_many(
            {"user_id": user_id, "revoked_at": None},
            {"$set": {"revoked_at": datetime.now(UTC)}},
        )


refresh_token_repo = RefreshTokenRepository()
