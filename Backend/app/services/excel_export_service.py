"""The Excel report: transactions, category summary, income and borrow/lend ledger."""
from __future__ import annotations

from datetime import datetime
from io import BytesIO
from typing import Any, Dict, List

from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.worksheet import Worksheet

# Shows 1234567.5 as 12,34,567.50.
_INR_FORMAT = r"[>=10000000]##\,##\,##\,##0.00;[>=100000]##\,##\,##0.00;##,##0.00"
_DATE_FORMAT = "dd mmm yyyy"
_HEADER_FILL = PatternFill(start_color="D9D9D9", end_color="D9D9D9", fill_type="solid")
_MAX_COLUMN_WIDTH = 50


def safe_cell(value: Any) -> Any:
    """Stop text from a merchant or statement running as a formula when the file is opened."""
    if isinstance(value, str) and value[:1] in ("=", "+", "-", "@"):
        return f"'{value}"
    if isinstance(value, datetime) and value.tzinfo:
        return value.replace(tzinfo=None)  # Excel has no time zones; the value is UTC
    return value


def _fill_sheet(
    ws: Worksheet, headers: List[str], rows: List[Dict[str, Any]], keys: List[str], money: set[str]
) -> None:
    ws.append(headers)
    for cell in ws[1]:
        cell.font = Font(bold=True)
        cell.fill = _HEADER_FILL
    ws.freeze_panes = "A2"

    for row in rows:
        ws.append([safe_cell(row[key]) for key in keys])
        for column, key in enumerate(keys, start=1):
            cell = ws.cell(row=ws.max_row, column=column)
            if key in money:
                cell.number_format = _INR_FORMAT
            elif key.endswith("date"):
                cell.number_format = _DATE_FORMAT

    for index, column in enumerate(ws.columns, start=1):
        longest = max(len(str(cell.value)) for cell in column if cell.value is not None)
        ws.column_dimensions[get_column_letter(index)].width = min(longest + 2, _MAX_COLUMN_WIDTH)


def build_excel(data: Dict[str, Any]) -> bytes:
    wb = Workbook()
    _fill_sheet(
        wb.active,
        ["Date", "Title", "Category", "Amount", "Payment Method", "Note"],
        data["expenses"],
        ["date", "title", "category", "amount", "payment_method", "note"],
        {"amount"},
    )
    wb.active.title = "Transactions"
    _fill_sheet(
        wb.create_sheet("Category Summary"),
        ["Category", "Total Amount", "% of Total"],
        data["categories"],
        ["category", "total", "percent"],
        {"total"},
    )
    _fill_sheet(
        wb.create_sheet("Income"),
        ["Date", "Title", "Source", "Amount", "Note"],
        data["income"],
        ["date", "title", "source", "amount", "note"],
        {"amount"},
    )
    _fill_sheet(
        wb.create_sheet("Borrow-Lend Ledger"),
        ["Date", "Contact", "Direction", "Amount", "Remaining", "Status", "Due Date", "Reason"],
        data["ledger"],
        ["date", "contact", "direction", "amount", "remaining", "status", "due_date", "reason"],
        {"amount", "remaining"},
    )

    out = BytesIO()
    wb.save(out)
    return out.getvalue()
