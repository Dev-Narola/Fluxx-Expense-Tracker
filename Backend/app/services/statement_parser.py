"""Reads a bank statement (PDF, XLSX, XLS, CSV or a bank's HTML "Excel" file) into transactions.

Banks put account details above the table and use many column names, so the header row
is found by looking for it rather than assuming it comes first. The file type is taken
from its first bytes, not its name: many banks send HTML or text files named .xls.
"""
from __future__ import annotations

import csv
import hashlib
import re
from datetime import date, datetime
from html.parser import HTMLParser
from io import BytesIO, StringIO
from typing import Any, Dict, List, Optional, Sequence
from zipfile import BadZipFile

from openpyxl import load_workbook
from openpyxl.utils.exceptions import InvalidFileException

MAX_FILE_BYTES = 5 * 1024 * 1024
MAX_ROWS = 5000
MAX_PDF_PAGES = 60
_HEADER_SEARCH_ROWS = 40
_MAX_TITLE_CHARS = 80
_MAX_NOTE_CHARS = 200

_DATE_COLUMNS = (
    "txn date", "transaction date", "tran date", "trans date", "date", "value date", "value dt",
    "posting date", "post date", "book date", "txn dt", "completed date", "started date",
)
_DEBIT_COLUMNS = ("debit", "withdrawal", "withdrawals", "dr", "paid out", "money out", "debit amount")
_CREDIT_COLUMNS = ("credit", "deposit", "deposits", "cr", "paid in", "money in", "credit amount")
_AMOUNT_COLUMNS = ("amount", "txn amount", "transaction amount", "amt")
_TYPE_COLUMNS = ("dr/cr", "cr/dr", "dr / cr", "cr / dr", "type", "txn type", "transaction type", "debit/credit")
_TEXT_COLUMNS = (
    "narration", "description", "particulars", "transaction details", "details",
    "transaction remarks", "remarks", "transaction description", "memo", "payee", "merchant", "name",
    "reference",
)
_DAY_FIRST = (
    "%d/%m/%Y", "%d-%m-%Y", "%d.%m.%Y", "%Y-%m-%d", "%d/%m/%y", "%d-%m-%y", "%d-%b-%Y", "%d-%b-%y",
    "%d %b %Y", "%d %b %y", "%d/%b/%Y", "%b %d, %Y", "%d %B %Y", "%d-%B-%Y", "%Y/%m/%d", "%d %b, %Y",
    "%b %d %Y", "%B %d, %Y",
)
_MONTH_FIRST = tuple(
    f.replace("%d/%m", "%m/%d").replace("%d-%m", "%m-%d").replace("%d.%m", "%m.%d") for f in _DAY_FIRST
)
_NUMERIC_DATE = re.compile(r"^\s*(\d{1,2})[/\-.](\d{1,2})[/\-.]\d{2,4}")
_UPI_NARRATION = re.compile(r"^UPI[/\-:](?:(?:DR|CR|P2[MPA]|\d+)[/\-:])*([A-Za-z][A-Za-z0-9 &._]{1,40})", re.I)
_CARD_NARRATION = re.compile(r"^(?:POS|ECOM|VPS|CARD)[\s/\-:]+(?:[\dXx*]+[\s/\-:]+)*([A-Za-z][A-Za-z0-9 &._]{1,40})", re.I)


class StatementError(ValueError):
    """The file can't be read as a statement. The message is safe to show the user."""

    code = "unreadable"


class StatementPasswordError(StatementError):
    """The PDF is locked. ``code`` is password_required or password_incorrect."""

    def __init__(self, message: str, code: str):
        super().__init__(message)
        self.code = code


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


def _month_first(values: Sequence[Any], default: bool) -> bool:
    """03/04/2026 is 3 April in most of the world and March 4 in the US. A day above 12
    anywhere in the column settles it; otherwise the user's country decides."""
    for value in values:
        if isinstance(value, (date, datetime)):
            continue
        match = _NUMERIC_DATE.match(str(value or ""))
        if match:
            first, second = int(match[1]), int(match[2])
            if first > 12:
                return False
            if second > 12:
                return True
    return default


def _parse_date(value: Any, month_first: bool = False) -> Optional[datetime]:
    if isinstance(value, datetime):
        return value
    if isinstance(value, date):
        return datetime(value.year, value.month, value.day)
    # Some banks add the time: 05/10/2026 14:32:11. The date is all we need.
    text = re.sub(r"[\sT]+\d{1,2}:\d{2}.*$", "", str(value or "").strip())
    text = re.sub(r"\s+", " ", text)
    for fmt in _MONTH_FIRST if month_first else _DAY_FIRST:
        try:
            parsed = datetime.strptime(text, fmt)
        except ValueError:
            continue
        return parsed if 1990 <= parsed.year <= 2100 else None
    return None


def _parse_amount(value: Any) -> float:
    """Handles 1,23,456.78, 1.234,56, ₹500, $12.50, (250.00), 500.00 Dr and 500.00-.
    Empty or unreadable gives 0."""
    if isinstance(value, bool):
        return 0.0
    if isinstance(value, (int, float)):
        return float(value)
    text = str(value or "").strip().lower()
    if not text or text in ("-", "--", "nil", "n/a"):
        return 0.0
    negative = text.startswith(("(", "-", "−")) or text.endswith(("dr", "dr.", "-"))
    for word in ("rs.", "inr", "cr.", "dr.", "cr", "dr"):
        text = text.replace(word, "")
    number = re.sub(r"[^\d.,]", "", text).strip(".,")
    if "," in number and "." in number:
        if number.rfind(",") > number.rfind("."):
            number = number.replace(".", "").replace(",", ".")  # 1.234,56
        else:
            number = number.replace(",", "")  # 1,234.56 and 1,23,456.78
    elif "," in number:
        head, _, tail = number.rpartition(",")
        decimal_comma = number.count(",") == 1 and len(tail) in (1, 2)
        number = f"{head}.{tail}" if decimal_comma else number.replace(",", "")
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
    if re.search(r"\b(POS|ECOM|VPS|CARD|VISA|MASTERCARD)\b", text):
        return "card"
    if re.search(r"\b(NEFT|IMPS|RTGS|ACH|SEPA|BACS|WIRE|TRANSFER)\b", text):
        return "netbanking"
    if "ATM" in text or "CASH" in text:
        return "cash"
    return "other"


# ── Reading each file type into rows of cells ─────────────────────────────────


def _decode(content: bytes) -> str:
    try:
        return content.decode("utf-8-sig")
    except UnicodeDecodeError:
        return content.decode("cp1252", errors="replace")


def _rows_from_csv(content: bytes) -> List[List[Any]]:
    text = _decode(content)
    try:
        dialect = csv.Sniffer().sniff(text[:4096], delimiters=",;\t|")
    except csv.Error:
        dialect = csv.excel
    return list(csv.reader(StringIO(text), dialect))


def _rows_from_xlsx(content: bytes) -> List[List[Any]]:
    try:
        workbook = load_workbook(BytesIO(content), read_only=True, data_only=True)
    except (BadZipFile, InvalidFileException, KeyError, OSError) as exc:
        raise StatementError("This file couldn't be read. Download the statement again and retry.") from exc
    rows = []
    for row in workbook.worksheets[0].iter_rows(values_only=True):
        rows.append(list(row))
        if len(rows) > MAX_ROWS + _HEADER_SEARCH_ROWS:
            break
    workbook.close()
    return rows


def _rows_from_xls(content: bytes) -> List[List[Any]]:
    """Old Excel (.xls). Dates are stored as numbers, so they're converted here."""
    import xlrd

    try:
        book = xlrd.open_workbook(file_contents=content, on_demand=True)
    except xlrd.XLRDError as exc:
        if "encrypt" in str(exc).lower():
            raise StatementError(
                "This Excel file is password-protected. Upload the PDF version of the statement "
                "instead, or open the file, remove the password and save it again."
            ) from exc
        raise StatementError("This Excel file couldn't be read. Download the statement again and retry.") from exc
    except Exception as exc:  # corrupt OLE container
        raise StatementError("This Excel file couldn't be read. Download the statement again and retry.") from exc
    sheet = book.sheet_by_index(0)
    rows = []
    for r in range(min(sheet.nrows, MAX_ROWS + _HEADER_SEARCH_ROWS)):
        row = []
        for c in range(sheet.ncols):
            cell = sheet.cell(r, c)
            if cell.ctype == xlrd.XL_CELL_DATE:
                try:
                    row.append(xlrd.xldate_as_datetime(cell.value, book.datemode))
                    continue
                except (ValueError, OverflowError):
                    pass
            row.append(cell.value)
        rows.append(row)
    book.release_resources()
    return rows


class _TableParser(HTMLParser):
    """Rows of an HTML table, or of an Excel 2003 XML sheet (<Row><Cell>)."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.rows: List[List[str]] = []
        self._row: Optional[List[str]] = None
        self._cell: Optional[List[str]] = None
        self._span = 1

    def handle_starttag(self, tag: str, attrs: List[Any]) -> None:
        attributes = dict(attrs)
        if tag in ("tr", "row"):
            self._row = []
        elif tag in ("td", "th", "cell") and self._row is not None:
            index = attributes.get("ss:index")
            if index and str(index).isdigit():
                self._row.extend([""] * max(0, int(index) - 1 - len(self._row)))
            span = attributes.get("colspan")
            self._span = int(span) if span and str(span).isdigit() else 1
            self._cell = []
        elif tag == "br" and self._cell is not None:
            self._cell.append(" ")

    def handle_endtag(self, tag: str) -> None:
        if tag in ("td", "th", "cell") and self._row is not None and self._cell is not None:
            self._row.append(" ".join("".join(self._cell).split()))
            self._row.extend([""] * (min(self._span, 20) - 1))
            self._cell = None
        elif tag in ("tr", "row") and self._row is not None:
            if any(self._row):
                self.rows.append(self._row)
            self._row = None

    def handle_data(self, data: str) -> None:
        if self._cell is not None:
            self._cell.append(data)


def _rows_from_html(content: bytes) -> List[List[Any]]:
    parser = _TableParser()
    parser.feed(_decode(content))
    parser.close()
    return parser.rows[: MAX_ROWS + _HEADER_SEARCH_ROWS]


def _pdf_tables(content: bytes, password: Optional[str]) -> List[List[List[Any]]]:
    """Two readings of the PDF's table: by its ruled lines, and by text alignment for
    statements drawn without lines. The caller keeps whichever finds more transactions."""
    import pdfplumber
    from pdfminer.pdfdocument import PDFPasswordIncorrect

    try:
        pdf = pdfplumber.open(BytesIO(content), password=password or "")
    except Exception as exc:
        cause: Optional[BaseException] = exc
        while cause is not None and not isinstance(cause, PDFPasswordIncorrect):
            cause = cause.__cause__ or cause.__context__  # pdfplumber wraps pdfminer's error
        if cause is not None or "password" in str(exc).lower():
            if password:
                raise StatementPasswordError("That password didn't open the statement. Try again.", "password_incorrect") from exc
            raise StatementPasswordError(
                "This statement is password-protected. Enter the password your bank gave you "
                "(often part of your name, date of birth or customer ID).",
                "password_required",
            ) from exc
        raise StatementError("This PDF couldn't be read. Download the statement again and retry.") from exc

    by_lines: List[List[Any]] = []
    by_position = _PositionReader()
    has_text = False
    with pdf:
        for page in pdf.pages[:MAX_PDF_PAGES]:
            if page.chars:
                has_text = True
            for table in page.extract_tables():
                by_lines.extend(table)
            by_position.read(page)
    if not has_text:
        raise StatementError(
            "This PDF is a scanned picture, so its text can't be read. Download the statement from "
            "net banking as a PDF, Excel or CSV file instead."
        )
    return [rows for rows in (by_lines, by_position.rows) if rows]


class _PositionReader:
    """Rebuilds a table drawn without lines: finds the header line, then puts each word
    under the header it sits beneath. Text that runs past its header (long narrations)
    stays with the column it started in."""

    def __init__(self) -> None:
        self.rows: List[List[Any]] = []
        self._headers: Optional[List[Dict[str, Any]]] = None

    @staticmethod
    def _lines(page: Any) -> List[List[Dict[str, Any]]]:
        words = page.extract_words(x_tolerance=1.5, y_tolerance=2, keep_blank_chars=False)
        lines: List[List[Dict[str, Any]]] = []
        for word in sorted(words, key=lambda w: (w["top"], w["x0"])):
            if lines and abs(lines[-1][0]["top"] - word["top"]) <= 2.5:
                lines[-1].append(word)
            else:
                lines.append([word])
        return [sorted(line, key=lambda w: w["x0"]) for line in lines]

    @staticmethod
    def _phrases(line: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
        """Words a space apart are one cell ('Withdrawal Amt.'); a wider gap starts the next."""
        cells: List[Dict[str, Any]] = []
        for word in line:
            gap_limit = max((word["bottom"] - word["top"]) * 0.6, 3)
            if cells and word["x0"] - cells[-1]["x1"] < gap_limit:
                cells[-1]["text"] += " " + word["text"]
                cells[-1]["x1"] = word["x1"]
            else:
                cells.append({"text": word["text"], "x0": word["x0"], "x1": word["x1"]})
        return cells

    def _column(self, word: Dict[str, Any]) -> int:
        headers = self._headers or []
        overlaps = [min(word["x1"], h["x1"]) - max(word["x0"], h["x0"]) for h in headers]
        best = max(range(len(headers)), key=lambda i: overlaps[i])
        if overlaps[best] > 0:
            return best
        left = [i for i, h in enumerate(headers) if h["x0"] <= word["x0"]]
        return left[-1] if left else 0

    def read(self, page: Any) -> None:
        for line in self._lines(page):
            cells = self._phrases(line)
            texts = [c["text"] for c in cells]
            if _map_columns(texts):
                self._headers = cells
                self.rows.append(texts)
                continue
            if not self._headers:
                continue
            row = [""] * len(self._headers)
            for word in line:
                col = self._column(word)
                row[col] = f"{row[col]} {word['text']}".strip()
            self.rows.append(row)


def _is_pdf(content: bytes) -> bool:
    return b"%PDF" in content[:1024]


def _looks_like_markup(content: bytes) -> bool:
    head = content[:4096].lstrip(b"\xef\xbb\xbf \t\r\n").lower()
    return head.startswith(b"<") and (b"<table" in content[:400_000].lower() or b"<row" in content[:400_000].lower())


# ── Turning rows into transactions ────────────────────────────────────────────


def _infer_columns(rows: List[List[Any]], month_first: bool) -> Optional[Dict[str, int]]:
    """Some exports (Wells Fargo, for one) have no header row. Guess the columns from what
    the first rows hold: one full of dates, one full of amounts, and the longest text."""
    sample = [row for row in rows[:30] if row and any(str(c or "").strip() for c in row)]
    if len(sample) < 2:
        return None
    width = max(len(row) for row in sample)

    def share(test) -> List[float]:
        return [
            sum(1 for row in sample if c < len(row) and test(row[c])) / len(sample) for c in range(width)
        ]

    dates = share(lambda v: _parse_date(v, month_first) is not None)
    date_col = next((c for c in range(width) if dates[c] >= 0.6), -1)
    amounts = share(lambda v: _parse_amount(v) != 0 and _parse_date(v, month_first) is None)
    amount_col = next((c for c in range(width) if c != date_col and amounts[c] >= 0.6), -1)
    if date_col == -1 or amount_col == -1:
        return None
    lengths = [
        sum(len(str(row[c] or "")) for row in sample if c < len(row)) if c not in (date_col, amount_col) else -1
        for c in range(width)
    ]
    text_col = max(range(width), key=lambda c: lengths[c])
    return {"date": date_col, "debit": -1, "credit": -1, "amount": amount_col, "type": -1,
            "text": text_col if lengths[text_col] > 0 else -1}


def _rows_to_items(rows: List[List[Any]], month_first_default: bool, *, join_wrapped: bool) -> List[Dict[str, Any]]:
    columns = None
    header_index = -1
    for index, row in enumerate(rows[:_HEADER_SEARCH_ROWS]):
        columns = _map_columns(row)
        if columns:
            header_index = index
            break
    body = rows[header_index + 1:]

    def cell(row: List[Any], name: str) -> Any:
        index = columns[name]
        return row[index] if 0 <= index < len(row) else None

    if columns:
        month_first = _month_first([cell(r, "date") for r in body[:400]], month_first_default)
    else:
        month_first = _month_first([v for r in rows[:50] for v in r], month_first_default)
        columns = _infer_columns(rows, month_first)
        if not columns:
            raise StatementError("Couldn't find the date and amount columns in this file.")
        body = rows

    records: List[Dict[str, Any]] = []
    for row in body:
        if not row:
            continue
        when = _parse_date(cell(row, "date"), month_first)
        narration = re.sub(r"\s+", " ", str(cell(row, "text") or "")).strip()
        if when is None:
            # A narration that wraps onto the next line in a PDF arrives as a row with
            # only text in it. Footers and "Opening balance" have money or no record before them.
            others = [str(c or "").strip() for i, c in enumerate(row) if i != columns["text"]]
            if join_wrapped and records and narration and not any(others) and len(records[-1]["narration"]) < 400:
                records[-1]["narration"] = f"{records[-1]['narration']} {narration}".strip()
            continue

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
            if re.search(r"\b(dr|debit|withdrawal)\b", marker) or marker.rstrip(" .").endswith("dr"):
                kind = "expense"
            elif re.search(r"\b(cr|credit|deposit)\b", marker) or marker.rstrip(" .").endswith("cr"):
                kind = "income"
            else:
                kind = "expense" if signed < 0 else "income"
            amount = abs(signed)
        records.append({"when": when, "kind": kind, "amount": amount, "narration": narration})
        if len(records) >= MAX_ROWS:
            break

    items: List[Dict[str, Any]] = []
    seen: Dict[str, int] = {}
    for record in records:
        when, kind, amount, narration = record["when"], record["kind"], record["amount"], record["narration"]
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
    return items


def parse_statement(
    filename: str,
    content: bytes,
    *,
    password: Optional[str] = None,
    month_first: bool = False,
) -> List[Dict[str, Any]]:
    """Returns transactions: type, title, amount, date, payment_method, note, external_id.

    ``password`` opens a locked PDF; it's used for this read only and never stored.
    ``month_first`` is the guess for dates like 03/04/2026 when the file doesn't settle it
    (True for US users)."""
    if len(content) > MAX_FILE_BYTES:
        raise StatementError("Statement must be 5 MB or smaller.")
    if not content.strip():
        raise StatementError("This file is empty.")
    extension = filename.rsplit(".", 1)[-1].lower() if "." in filename else ""

    if _is_pdf(content):
        candidates = _pdf_tables(content, password)
        join_wrapped = True
    elif content.startswith(b"PK"):
        candidates = [_rows_from_xlsx(content)]
        join_wrapped = False
    elif content.startswith(b"\xd0\xcf\x11\xe0"):
        candidates = [_rows_from_xls(content)]
        join_wrapped = False
    elif _looks_like_markup(content):
        candidates = [_rows_from_html(content)]
        join_wrapped = False
    elif extension == "xlsx":
        raise StatementError("This file couldn't be read. Download the statement again and retry.")
    elif extension in ("csv", "txt", "xls", "tsv", "") or b"\x00" not in content[:4096]:
        candidates = [_rows_from_csv(content)]
        join_wrapped = False
    else:
        raise StatementError("Upload a PDF, Excel (.xlsx or .xls) or CSV statement.")

    best: List[Dict[str, Any]] = []
    error: Optional[StatementError] = None
    for rows in candidates:
        try:
            items = _rows_to_items(rows, month_first, join_wrapped=join_wrapped)
        except StatementError as exc:
            error = exc
            continue
        if len(items) > len(best):
            best = items
    if best:
        return best
    if error and not _is_pdf(content):
        raise error
    raise StatementError(
        "No transactions were found in this file. If it's a PDF, try the Excel or CSV download "
        "from your bank instead."
    )
