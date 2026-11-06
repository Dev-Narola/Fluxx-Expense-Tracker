from datetime import date
from enum import Enum
from typing import List, Optional

from beanie import PydanticObjectId
from pydantic import BaseModel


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
    category_ids: Optional[List[PydanticObjectId]] = None  # None or empty means all categories
