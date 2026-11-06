"""The export endpoint returns a real file: 4-sheet Excel, PDF or CSV."""
from __future__ import annotations

from datetime import datetime, timezone
from io import BytesIO

from openpyxl import load_workbook

from app.models import (
    Contact, Expense, ExpenseCategory, IncomeEntry, IncomeSource, LedgerDirection, LedgerEntry,
    PaymentMethod,
)
from app.services.pdf_export_service import format_inr

DAY = datetime(2026, 3, 15, tzinfo=timezone.utc)
RANGE = {"start_date": "2026-03-01", "end_date": "2026-03-31"}


async def _seed(user):
    food = await ExpenseCategory.find_one(ExpenseCategory.name == "Food")
    bills = await ExpenseCategory.find_one(ExpenseCategory.name == "Bills")

    async def expense(title, amount, category, when=DAY, **kwargs):
        await Expense(
            user_id=user.id, title=title, amount=amount, category_id=category.id, date=when,
            payment_method=PaymentMethod.UPI, **kwargs,
        ).insert()

    await expense("Lunch", 300.0, food)
    await expense("=HYPERLINK(evil)", 100.0, food)
    await expense("Power", 600.0, bills)
    await expense("Deleted", 999.0, food, is_deleted=True)
    await expense("Other month", 999.0, food, when=datetime(2026, 5, 1, tzinfo=timezone.utc))
    await IncomeEntry(user_id=user.id, title="Salary", amount=50000.0, source=IncomeSource.SALARY, date=DAY).insert()
    contact = Contact(user_id=user.id, name="Rohan", phone="+919876543210")
    await contact.insert()
    await LedgerEntry(
        user_id=user.id, contact_id=contact.id, direction=LedgerDirection.LENT, amount=1200.0,
        remaining_amount=700.0, date=DAY,
    ).insert()
    return food


async def test_excel_has_the_four_prd_sheets_with_numeric_amounts(api, account):
    await _seed(account[0])
    r = await api.post("/v1/export/transactions", json={**RANGE, "format": "excel"})

    assert r.status_code == 200, r.text
    assert 'filename="flux_2026-03-01_to_2026-03-31.xlsx"' in r.headers["content-disposition"]

    wb = load_workbook(BytesIO(r.content))
    assert wb.sheetnames == ["Transactions", "Category Summary", "Income", "Borrow-Lend Ledger"]

    rows = list(wb["Transactions"].values)
    assert rows[0] == ("Date", "Title", "Category", "Amount", "Payment Method", "Note")
    assert {row[1] for row in rows[1:]} == {"Lunch", "'=HYPERLINK(evil)", "Power"}  # not a live formula
    assert all(isinstance(row[3], (int, float)) for row in rows[1:])  # a number, not "₹300"

    summary = {row[0]: (row[1], row[2]) for row in list(wb["Category Summary"].values)[1:]}
    assert summary == {"Bills": (600.0, 60.0), "Food": (400.0, 40.0)}
    assert list(wb["Income"].values)[1][1:4] == ("Salary", "Salary", 50000.0)
    ledger = list(wb["Borrow-Lend Ledger"].values)[1]
    assert ledger[1:6] == ("Rohan", "Lent", 1200.0, 700.0, "Pending")


async def test_category_filter_limits_expenses(api, account):
    food = await _seed(account[0])
    r = await api.post(
        "/v1/export/transactions",
        json={**RANGE, "format": "excel", "filter": "expense", "category_ids": [str(food.id)]},
    )
    wb = load_workbook(BytesIO(r.content))
    assert {row[2] for row in list(wb["Transactions"].values)[1:]} == {"Food"}
    assert len(list(wb["Income"].values)) == 1  # header only: filter is expense


async def test_empty_range_still_gives_a_valid_workbook(api, account):
    r = await api.post(
        "/v1/export/transactions",
        json={"start_date": "2020-01-01", "end_date": "2020-01-02", "format": "excel"},
    )
    assert r.status_code == 200
    assert len(load_workbook(BytesIO(r.content)).sheetnames) == 4


async def test_pdf_and_csv_download(api, account):
    await _seed(account[0])
    pdf = await api.post("/v1/export/transactions", json={**RANGE, "format": "pdf"})
    assert pdf.status_code == 200 and pdf.content.startswith(b"%PDF")
    assert pdf.headers["content-type"] == "application/pdf"

    csv_file = await api.post("/v1/export/transactions", json={**RANGE, "format": "csv"})
    text = csv_file.content.decode("utf-8-sig")
    assert text.splitlines()[0] == "Date,Type,Title,Category,Amount,Payment Method,Note"
    assert "'=HYPERLINK(evil)" in text and "Salary" in text


async def test_end_before_start_is_rejected(api, account):
    r = await api.post(
        "/v1/export/transactions",
        json={"start_date": "2026-03-02", "end_date": "2026-03-01", "format": "csv"},
    )
    assert r.status_code == 400


def test_indian_number_grouping():
    assert format_inr(1234567.5) == "12,34,567.50"
    assert format_inr(100000) == "1,00,000.00"
    assert format_inr(999) == "999.00"
    assert format_inr(-1500) == "-1,500.00"
