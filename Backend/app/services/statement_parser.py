"""Reads a bank statement (CSV or XLSX) into transactions.

Indian banks put account details above the table and use many column names, so the
header row is found by looking for it rather than assuming it comes first.
"""
from __future__ import annotations

import csv
import hashlib
import re
from datetime import date, datetime
from io import BytesIO, StringIO
from typing import Any, Dict, List, Optional
from zipfile import BadZipFile

from openpyxl import load_workbook
from openpyxl.utils.exceptions import InvalidFileException

MAX_FILE_BYTES = 5 * 1024 * 1024
MAX_ROWS = 5000
_HEADER_SEARCH_ROWS = 40
_MAX_TITLE_CHARS = 80
_MAX_NOTE_CHARS = 200

_DATE_COLUMNS = (
    "txn date", "transaction date", "tran date", "trans date", "date", "value date", "value dt",
    "posting date", "post date", "book date", "txn dt",
)
_DEBIT_COLUMNS = ("debit", "withdrawal", "withdrawals", "dr", "paid out")
_CREDIT_COLUMNS = ("credit", "deposit", "deposits", "cr", "paid in")
_AMOUNT_COLUMNS = ("amount", "txn amount", "transaction amount", "amt")
_TYPE_COLUMNS = ("dr/cr", "cr/dr", "dr / cr", "cr / dr", "type", "txn type", "transaction type", "debit/credit")
_TEXT_COLUMNS = (
    "narration", "description", "particulars", "transaction details", "details",
    "transaction remarks", "remarks", "transaction description",
)
_DATE_FORMATS = (
    "%d/%m/%Y", "%d-%m-%Y", "%d.%m.%Y", "%Y-%m-%d", "%d/%m/%y", "%d-%m-%y", "%d-%b-%Y", "%d-%b-%y",
    "%d %b %Y", "%d %b %y", "%d/%b/%Y", "%b %d, %Y", "%d %B %Y", "%d-%B-%Y", "%Y/%m/%d",
)
_UPI_NARRATION = re.compile(r"^UPI[/\-:](?:(?:DR|CR|P2[MPA]|\d+)[/\-:])*([A-Za-z][A-Za-z0-9 &._]{1,40})", re.I)
_CARD_NARRATION = re.compile(r"^(?:POS|ECOM|VPS|CARD)[\s/\-:]+(?:[\dXx*]+[\s/\-:]+)*([A-Za-z][A-Za-z0-9 &._]{1,40})", re.I)


class StatementError(ValueError):
    """The file can't be read as a statement. The message is safe to show the user."""


def _normalize(header: Any) -> str:
    text = re.sub(r"\(.*?\)|[.:]|\b(?:inr|rs)\b", " ", str(header or "").lower())
    return re.sub(r"\s+", " ", text).strip()


def _find_column(headers: List[str], names: tuple, *, avoid: str = "balance") -> int:
    """Exact name first, in priority order, then a column whose name contains one."""
    for name in names:
        if name in headers:
            return headers.index(name)
    for name in names:
        if len(name) < 3:
            continue  # "dr" and "cr" would match inside other words
        for index, header in enumerate(headers):
            if name in header and avoid not in header:
                return index
    return -1


def _map_columns(row: List[Any]) -> Optional[Dict[str, int]]:
    headers = [_normalize(cell) for cell in row]
    columns = {
        "date": _find_column(headers, _DATE_COLUMNS),
        "debit": _find_column(headers, _DEBIT_COLUMNS),
        "credit": _find_column(headers, _CREDIT_COLUMNS),
        "amount": _find_column(headers, _AMOUNT_COLUMNS),
        "type": _find_column(headers, _TYPE_COLUMNS),
        "text": _find_column(headers, _TEXT_COLUMNS),
    }
    has_money = columns["amount"] != -1 or (columns["debit"] != -1 and columns["credit"] != -1)
    return columns if columns["date"] != -1 and has_money else None


def _parse_date(value: Any) -> Optional[datetime]:
    if isinstance(value, datetime):
        return value
    if isinstance(value, date):
        return datetime(value.year, value.month, value.day)
    # Some banks add the time: 05/10/2026 14:32:11. The date is all we need.
    text = re.sub(r"[\sT]+\d{1,2}:\d{2}.*$", "", str(value or "").strip())
    for fmt in _DATE_FORMATS:
        try:
            return datetime.strptime(text, fmt)
        except ValueError:
            continue
    return None


def _parse_amount(value: Any) -> float:
    """Handles 1,23,456.78, ₹500, (250.00) and 500.00 Dr. Empty or unreadable gives 0."""
    if isinstance(value, (int, float)):
        return float(value)
    text = str(value or "").strip().lower()
    if not text or text in ("-", "--", "nil"):
        return 0.0
    negative = text.startswith("(") or text.startswith("-") or text.endswith("dr")
    number = re.sub(r"[^\d.]", "", text.replace("cr", "").replace("dr", "").replace("rs.", ""))
    try:
        amount = float(number)
    except ValueError:
        return 0.0
    return -amount if negative else amount


def _clean_title(narration: str) -> str:
    for pattern in (_UPI_NARRATION, _CARD_NARRATION):
        match = pattern.match(narration)
        if match:
            title = match.group(1).strip()
            return title.title() if title.isupper() else title
    return narration[:_MAX_TITLE_CHARS].strip() or "Imported transaction"


def _payment_method(narration: str) -> str:
    text = narration.upper()
    if "UPI" in text:
        return "upi"
    if re.search(r"\b(POS|ECOM|VPS|CARD)\b", text):
        return "card"
    if re.search(r"\b(NEFT|IMPS|RTGS)\b", text):
        return "netbanking"
    if "ATM" in text or "CASH" in text:
        return "cash"
    return "other"


def _rows_from_csv(content: bytes) -> List[List[Any]]:
    try:
        text = content.decode("utf-8-sig")
    except UnicodeDecodeError:
        text = content.decode("latin-1")
    try:
        dialect = csv.Sniffer().sniff(text[:4096], delimiters=",;\t|")
    except csv.Error:
        dialect = csv.excel
    return list(csv.reader(StringIO(text), dialect))


def _rows_from_xlsx(content: bytes) -> List[List[Any]]:
    try:
        workbook = load_workbook(BytesIO(content), read_only=True, data_only=True)
    except (BadZipFile, InvalidFileException, KeyError, OSError) as exc:
        raise StatementError("This file couldn't be read. Export it again as CSV or XLSX.") from exc
    rows = []
    for row in workbook.worksheets[0].iter_rows(values_only=True):
        rows.append(list(row))
        if len(rows) > MAX_ROWS + _HEADER_SEARCH_ROWS:
            break
    workbook.close()
    return rows


def parse_statement(filename: str, content: bytes) -> List[Dict[str, Any]]:
    """Returns transactions: type, title, amount, date, payment_method, note, external_id."""
    if len(content) > MAX_FILE_BYTES:
        raise StatementError("Statement must be 5 MB or smaller.")
    extension = filename.rsplit(".", 1)[-1].lower() if "." in filename else ""
    if extension == "csv":
        rows = _rows_from_csv(content)
    elif extension == "xlsx":
        rows = _rows_from_xlsx(content)
    elif extension == "xls":
        raise StatementError("Old .xls files aren't supported. Save it as .xlsx or .csv and try again.")
    else:
        raise StatementError("Upload a CSV or XLSX statement.")

    columns = None
    header_index = 0
    for index, row in enumerate(rows[:_HEADER_SEARCH_ROWS]):
        columns = _map_columns(row)
        if columns:
            header_index = index
            break
    if not columns:
        raise StatementError("Couldn't find the date and amount columns in this file.")

    def cell(row: List[Any], name: str) -> Any:
        index = columns[name]
        return row[index] if 0 <= index < len(row) else None

    items: List[Dict[str, Any]] = []
    seen: Dict[str, int] = {}
    for row in rows[header_index + 1:]:
        when = _parse_date(cell(row, "date"))
        if when is None:
            continue  # blank lines, "Opening balance", totals and footers

        if columns["debit"] != -1 and columns["credit"] != -1:
            debit = abs(_parse_amount(cell(row, "debit")))
            credit = abs(_parse_amount(cell(row, "credit")))
            if debit <= 0 and credit <= 0:
                continue
            kind, amount = ("expense", debit) if debit > 0 else ("income", credit)
        else:
            raw_amount = cell(row, "amount")
            signed = _parse_amount(raw_amount)
            if signed == 0:
                continue
            marker = str(cell(row, "type") or raw_amount or "").lower()
            if re.search(r"\b(dr|debit|withdrawal)\b", marker) or marker.rstrip().endswith("dr"):
                kind = "expense"
            elif re.search(r"\b(cr|credit|deposit)\b", marker) or marker.rstrip().endswith("cr"):
                kind = "income"
            else:
                kind = "expense" if signed < 0 else "income"
            amount = abs(signed)

        narration = re.sub(r"\s+", " ", str(cell(row, "text") or "")).strip()
        # Two identical lines on one statement are two real payments, so count occurrences.
        base = f"stmt|{when:%Y-%m-%d}|{kind}|{amount:.2f}|{narration.lower()}"
        seen[base] = seen.get(base, 0) + 1
        items.append({
            "type": kind,
            "title": _clean_title(narration),
            "amount": round(amount, 2),
            "date": when,
            "payment_method": _payment_method(narration),
            "note": narration[:_MAX_NOTE_CHARS],
            "external_id": hashlib.sha256(f"{base}|{seen[base]}".encode()).hexdigest(),
        })
        if len(items) >= MAX_ROWS:
            break

    if not items:
        raise StatementError("No transactions were found in this file.")
    return items
