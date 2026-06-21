"""Export router — Asynchronous Excel, PDF, and CSV generation."""
import uuid
import logging
from fastapi import APIRouter, Depends, HTTPException, BackgroundTasks, status
from app.models.user import User
from app.utils.dependencies import get_current_user
from app.schemas.export import ExportRequest, ExportResponse
from app.background.export_tasks import process_export_task

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post("/transactions", response_model=ExportResponse, status_code=status.HTTP_202_ACCEPTED)
async def request_export(
    request: ExportRequest,
    background_tasks: BackgroundTasks,
    current_user: User = Depends(get_current_user),
):
    """
    Request an export of transactions. 
    The export is processed in the background and emailed to the user.
    """
    if request.end_date < request.start_date:
        raise HTTPException(status_code=400, detail="end_date cannot be before start_date")
        
    job_id = str(uuid.uuid4())
    
    background_tasks.add_task(
        process_export_task,
        user=current_user,
        start_date=request.start_date,
        end_date=request.end_date,
        format_type=request.format.value,
        filter_type=request.filter.value,
        job_id=job_id
    )
    
    logger.info(f"Export job {job_id} scheduled for user {current_user.email}")
    
    return ExportResponse(
        message="Your export request has been received successfully. The report is being prepared and will be sent to your registered email within 1–2 hours.",
        job_id=job_id
    )
