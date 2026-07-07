"""
Export router — async Excel, PDF, and CSV generation.

Dispatches via QStash (``publish_task("process_export_job", ...)``) so
the work runs durably on the same web service via the
``/internal/tasks/process_export_job`` route. Falls back to FastAPI
BackgroundTasks when QStash publish fails (broker outage) so the user
is never blocked during an incident.
"""
from __future__ import annotations

import logging
import uuid

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, status

from app.background.export_tasks import process_export
from app.models.user import User
from app.schemas.export import ExportRequest, ExportResponse
from app.services.qstash_client import publish_task
from app.utils.dependencies import get_current_user

logger = logging.getLogger(__name__)
router = APIRouter()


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

    payload = {
        "user_id": user_id,
        "start_date_iso": request.start_date.isoformat(),
        "end_date_iso": request.end_date.isoformat(),
        "format_type": request.format.value,
        "filter_type": request.filter.value,
        "job_id": job_id,
    }

    try:
        await publish_task("process_export_job", payload)
        logger.info("QStash export job %s dispatched for user %s", job_id, user_id)
        return ExportResponse(
            message=(
                "Your export request has been received. The report is being "
                "prepared and will be sent to your registered email."
            ),
            job_id=job_id,
        )
    except Exception as exc:
        # QStash unreachable — fall back to in-process so the user isn't blocked.
        logger.exception(
            "QStash publish failed for export %s, falling back to BackgroundTasks: %s",
            job_id,
            exc,
        )

    from datetime import date as _date

    background_tasks.add_task(
        process_export,
        user_id=user_id,
        start_date_iso=request.start_date.isoformat(),
        end_date_iso=request.end_date.isoformat(),
        format_type=request.format.value,
        filter_type=request.filter.value,
        job_id=job_id,
    )
    logger.info("In-process export job %s scheduled for user %s", job_id, user_id)
    return ExportResponse(
        message=(
            "Your export request has been received. The report is being "
            "prepared and will be sent to your registered email."
        ),
        job_id=job_id,
    )
