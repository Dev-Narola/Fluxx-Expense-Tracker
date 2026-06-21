from pydantic import BaseModel, Field
from datetime import date
from enum import Enum


class ExportFormat(str, Enum):
    PDF = "pdf"
    EXCEL = "excel"
    CSV = "csv"


class ExportFilter(str, Enum):
    INCOME = "income"
    EXPENSE = "expense"
    BOTH = "both"


class ExportRequest(BaseModel):
    start_date: date
    end_date: date
    format: ExportFormat
    filter: ExportFilter = ExportFilter.BOTH


class ExportResponse(BaseModel):
    message: str
    job_id: str
