"""Export router — Excel and PDF generation."""
from fastapi import APIRouter

router = APIRouter()


@router.post("/excel")
async def export_excel():
    """Generate Excel file, returns download URL."""
    pass


@router.post("/pdf")
async def export_pdf():
    """Generate PDF report, returns download URL."""
    pass
