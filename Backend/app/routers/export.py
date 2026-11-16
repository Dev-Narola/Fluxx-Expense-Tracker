"""Export router: builds the report and returns the file for the app to save and share."""
from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Request, Response

from app.core.limiter import limiter
from app.models.user import User
from app.schemas.export import ExportRequest
from app.services.export_service import ExportService
from app.utils.dependencies import get_current_user

router = APIRouter()


@router.post("/transactions")
@limiter.limit("10/minute")
async def export_transactions(
    request: Request,
    body: ExportRequest,
    current_user: User = Depends(get_current_user),
) -> Response:
    """Excel (4 sheets), PDF or CSV for a date range, returned as a file download."""
    if body.end_date < body.start_date:
        raise HTTPException(status_code=400, detail="end_date cannot be before start_date")

    content, filename, media_type = await ExportService.build_file(current_user, body)
    return Response(
        content=content,
        media_type=media_type,
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )
