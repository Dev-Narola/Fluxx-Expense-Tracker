"""
Export router — async Excel, PDF, and CSV generation.

Dispatches via Celery (``process_export_job.delay``) by default for
durability across web dynos / restarts. Falls back to FastAPI
BackgroundTasks when the ``EXPORT_USE_CELERY`` env flag is false (useful
for local tests / single-dyno setups without a worker).
"""
from __future__ import annotations

import logging
import uuid

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, status

from app.background.export_tasks import (
    process_export_async,
    process_export_job,
)
from app.models.user import User
from app.schemas.export import ExportRequest, ExportResponse
from app.core.config import settings
from app.utils.dependencies import get_current_user

logger = logging.getLogger(__name__)
router = APIRouter()


def _use_celery() -> bool:
    """Whether to dispatch via Celery (durable) or BackgroundTasks (ephemeral)."""
    return settings.EXPORT_USE_CELERY


@router.post(
    "/transactions",
    response_model=ExportResponse,
    status_code=status.HTTP_202_ACCEPTED,
)
async def request_export(
    request: ExportRequest,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
) -> ExportResponse:
    """Queue an export of transactions for the current user."""
    if request.end_date < request.start_date:
        raise HTTPException(
            status_code=400, detail="end_date cannot be before start_date"
        )

    job_id = str(uuid.uuid4())
    user_id = str(current_user.id)

    if _use_celery():
        try:
            process_export_job.delay(  # type: ignore[attr-defined]
                user_id=user_id,
                start_date_iso=request.start_date.isoformat(),
                end_date_iso=request.end_date.isoformat(),
                format_type=request.format.value,
                filter_type=request.filter.value,
                job_id=job_id,
            )
            logger.info(
                "Celery export job %s dispatched for user %s", job_id, user_id
            )
            return ExportResponse(
                message=(
                    "Your export request has been received. The report is being "
                    "prepared and will be sent to your registered email."
                ),
                job_id=job_id,
            )
        except Exception as exc:
            # If Celery broker is unreachable, fall back to in-process to keep the
            # user unblocked during incidents.
            logger.exception(
                "Celery dispatch failed for job %s, falling back to BackgroundTasks: %s",
                job_id,
                exc,
            )

    # Fallback / single-dyno path
    background_tasks.add_task(
        process_export_async,
        user=current_user,
        start_date=request.start_date,
        end_date=request.end_date,
        format_type=request.format.value,
        filter_type=request.filter.value,
        job_id=job_id,
    )
    logger.info(
        "In-process export job %s scheduled for user %s", job_id, user_id
    )
    return ExportResponse(
        message=(
            "Your export request has been received. The report is being "
            "prepared and will be sent to your registered email."
        ),
        job_id=job_id,
    )
