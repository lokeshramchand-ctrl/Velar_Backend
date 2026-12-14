import asyncio
import logging

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from pydantic import BaseModel

from core.jwt_auth import require_scope
from core.pagination import PaginationParams, total_pages
from core.rate_limiter import limiter
from core.security import validate_admin_key
from models.schemas import JobStatus, StatementStatus, User, UserRole
from repositories.job_repository import job_repo
from repositories.refresh_token_repository import refresh_token_repo
from repositories.statement_repository import statement_repo
from repositories.user_repository import user_repo

logger = logging.getLogger(__name__)

# Operator API, consumed only by the admin-dashboard BFF. Three gates stack:
# the client API key (app.py), the separate admin key (below), and a JWT that
# carries the "admin" scope. The per-route limits are wide because every admin
# reaches this API through the BFF's single IP.
router = APIRouter(prefix="/admin", tags=["Admin"], dependencies=[Depends(validate_admin_key)])

AdminUser = Depends(require_scope("admin"))


def _page(items: list, pagination: PaginationParams, total: int) -> dict:
    return {
        "items": items,
        "page": pagination.page,
        "page_size": pagination.page_size,
        "total": total,
        "total_pages": total_pages(total, pagination.page_size),
    }


async def _require_user(user_id: str) -> User:
    user = await user_repo.get_by_id(user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    return user


@router.get("/health")
async def admin_health():
    """Verifies the admin key is valid."""
    return {"status": "ok", "service": "admin-api"}


@router.get("/overview")
@limiter.limit("60/minute")
async def get_overview(request: Request, admin: User = AdminUser):
    """Landing-page KPIs, counted server-side instead of shipping collections."""
    total, active, admins, jobs_by_status, statements_by_status = await asyncio.gather(
        user_repo.count_all(),
        user_repo.count_active(),
        user_repo.count_admins(),
        job_repo.count_by_status(),
        statement_repo.count_by_status(),
    )
    return {
        "users": {"total": total, "active": active, "admins": admins},
        "jobs_by_status": jobs_by_status,
        "statements_by_status": statements_by_status,
    }


@router.get("/users")
@limiter.limit("30/minute")
async def list_users(request: Request, pagination: PaginationParams = Depends(), admin: User = AdminUser):
    users, total = await user_repo.list_page(pagination.page, pagination.page_size)
    items = [
        {
            "id": u.id,
            "email": u.email,
            "full_name": u.full_name,
            "is_active": u.is_active,
            "role": u.role,
            "created_at": u.created_at,
        }
        for u in users
    ]
    return _page(items, pagination, total)


@router.get("/users/{user_id}")
@limiter.limit("30/minute")
async def get_user(request: Request, user_id: str, admin: User = AdminUser):
    user = await _require_user(user_id)
    return {
        "id": user.id,
        "email": user.email,
        "full_name": user.full_name,
        "is_active": user.is_active,
        "role": user.role,
        "created_at": user.created_at,
        "updated_at": user.updated_at,
    }


@router.patch("/users/{user_id}/active")
@limiter.limit("60/minute")
async def set_user_active(request: Request, user_id: str, active: bool, admin: User = AdminUser):
    if user_id == admin.id and not active:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="You cannot deactivate your own account")
    user = await _require_user(user_id)
    await user_repo.update_user(user.id, {"is_active": active})
    logger.info("Admin %s set active=%s for user %s", admin.id, active, user_id)
    return {"id": user.id, "email": user.email, "is_active": active}


class UpdateRoleRequest(BaseModel):
    role: UserRole


@router.patch("/users/{user_id}/role")
@limiter.limit("60/minute")
async def set_user_role(request: Request, user_id: str, payload: UpdateRoleRequest, admin: User = AdminUser):
    """How every admin after the first (scripts/create_admin.py) is created."""
    if user_id == admin.id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Cannot change your own role - have another admin do it.",
        )
    await _require_user(user_id)
    updated = await user_repo.update_user(user_id, {"role": payload.role.value})
    logger.info("Admin %s set role=%s for user %s", admin.id, payload.role.value, user_id)
    return {"id": updated.id, "email": updated.email, "role": updated.role}


@router.delete("/users/{user_id}", status_code=status.HTTP_204_NO_CONTENT)
@limiter.limit("10/minute")
async def deactivate_user(request: Request, user_id: str, admin: User = AdminUser):
    """Soft delete: the account is disabled and every session revoked, data is kept."""
    if user_id == admin.id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="You cannot delete your own account")
    await _require_user(user_id)
    await refresh_token_repo.revoke_all_for_user(user_id)
    await user_repo.update_user(user_id, {"is_active": False})
    logger.info("Admin %s deactivated user %s", admin.id, user_id)


@router.get("/jobs")
@limiter.limit("60/minute")
async def list_jobs(
    request: Request,
    pagination: PaginationParams = Depends(),
    job_status: JobStatus | None = Query(None, alias="status"),
    admin: User = AdminUser,
):
    jobs, total = await job_repo.list_all(pagination.page, pagination.page_size, status_filter=job_status)
    items = [
        {
            "id": j.id,
            "user_id": j.user_id,
            "job_type": j.job_type,
            "resource_type": j.resource_type,
            "resource_id": j.resource_id,
            "status": j.status,
            "stage": j.stage,
            "progress_percent": j.progress_percent,
            "error_message": j.error_message,
            "created_at": j.created_at,
            "started_at": j.started_at,
            "completed_at": j.completed_at,
        }
        for j in jobs
    ]
    return _page(items, pagination, total)


@router.get("/statements")
@limiter.limit("60/minute")
async def list_statements(
    request: Request,
    pagination: PaginationParams = Depends(),
    processing_status: StatementStatus | None = Query(None),
    user_id: str | None = Query(None, description="Filter to one user's statements"),
    admin: User = AdminUser,
):
    statements, total = await statement_repo.list_all(
        pagination.page, pagination.page_size, status_filter=processing_status, user_id_filter=user_id
    )
    items = [
        {
            "id": s.id,
            "user_id": s.user_id,
            "original_filename": s.original_filename,
            "file_size_bytes": s.file_size_bytes,
            "period_start": s.period_start,
            "period_end": s.period_end,
            "transaction_count": s.transaction_count,
            "processing_status": s.processing_status,
            "reconciliation_ok": s.reconciliation_ok,
            "error_message": s.error_message,
            "uploaded_at": s.uploaded_at,
            "processing_completed_at": s.processing_completed_at,
        }
        for s in statements
    ]
    return _page(items, pagination, total)
