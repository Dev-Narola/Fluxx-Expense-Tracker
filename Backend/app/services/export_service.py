"""Collects a user's data for a date range and turns it into a report file."""
from __future__ import annotations

import asyncio
import csv
from datetime import datetime
from io import StringIO
from typing import Any, Dict, List, Tuple

from app.models import Contact, Expense, ExpenseCategory, IncomeEntry, LedgerEntry, User
from app.schemas.export import ExportFilter, ExportFormat, ExportRequest
from app.services.excel_export_service import build_excel, safe_cell
from app.services.pdf_export_service import build_pdf

XLSX_TYPE = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"


class ExportService:
    @staticmethod
    async def collect(user: User, req: ExportRequest) -> Dict[str, Any]:
        """Everything a report needs, as plain rows sorted newest first."""
        start = datetime.combine(req.start_date, datetime.min.time())
        end = datetime.combine(req.end_date, datetime.max.time())
        in_range = {"user_id": user.id, "date": {"$gte": start, "$lte": end}}

        categories = await ExpenseCategory.find(
            {"$or": [{"is_default": True}, {"user_id": user.id}]}
        ).to_list()
        category_names = {c.id: c.name for c in categories}

        expenses: List[Dict[str, Any]] = []
        if req.filter != ExportFilter.INCOME:
            query: Dict[str, Any] = {**in_range, "is_deleted": False}
            if req.category_ids:
                query["category_id"] = {"$in": req.category_ids}
            for e in await Expense.find(query).sort("-date").to_list():
                expenses.append({
                    "date": e.date,
                    "title": e.title,
                    "category": category_names.get(e.category_id, "Other"),
                    "amount": e.amount,
                    "payment_method": e.payment_method.value.title(),
                    "note": e.note or "",
                })

        income: List[Dict[str, Any]] = []
        if req.filter != ExportFilter.EXPENSE:
            for i in await IncomeEntry.find(in_range).sort("-date").to_list():
                income.append({
                    "date": i.date,
                    "title": i.title,
                    "source": i.source.value.title(),
                    "amount": i.amount,
                    "note": i.note or "",
                })

        contacts = {c.id: c.name for c in await Contact.find({"user_id": user.id}).to_list()}
        ledger = [
            {
                "date": entry.date,
                "contact": contacts.get(entry.contact_id, "Unknown"),
                "direction": entry.direction.value.title(),
                "amount": entry.amount,
                "remaining": entry.remaining_amount,
                "status": entry.status.value.replace("_", " ").title(),
                "due_date": entry.due_date,
                "reason": entry.reason or "",
            }
            for entry in await LedgerEntry.find(in_range).sort("-date").to_list()
        ]

        totals: Dict[str, float] = {}
        for row in expenses:
            totals[row["category"]] = totals.get(row["category"], 0.0) + row["amount"]
        total_spent = sum(totals.values())
        total_income = sum(row["amount"] for row in income)

        return {
            "currency": user.currency,
            "expenses": expenses,
            "income": income,
            "ledger": ledger,
            "categories": [
                {
                    "category": name,
                    "total": total,
                    "percent": round(total / total_spent * 100, 1) if total_spent else 0.0,
                }
                for name, total in sorted(totals.items(), key=lambda kv: kv[1], reverse=True)
            ],
            "total_spent": total_spent,
            "total_income": total_income,
        }

    @classmethod
    async def build_file(cls, user: User, req: ExportRequest) -> Tuple[bytes, str, str]:
        """Returns (file bytes, file name, media type)."""
        data = await cls.collect(user, req)
        name = f"flux_{req.start_date:%Y-%m-%d}_to_{req.end_date:%Y-%m-%d}"
        # File generation is CPU work: keep it off the event loop.
        if req.format == ExportFormat.EXCEL:
            return await asyncio.to_thread(build_excel, data), f"{name}.xlsx", XLSX_TYPE
        if req.format == ExportFormat.PDF:
            period = f"{req.start_date:%d %b %Y} - {req.end_date:%d %b %Y}"
            return await asyncio.to_thread(build_pdf, data, period), f"{name}.pdf", "application/pdf"
        return _build_csv(data), f"{name}.csv", "text/csv"


def _build_csv(data: Dict[str, Any]) -> bytes:
    out = StringIO()
    writer = csv.writer(out)
    writer.writerow(["Date", "Type", "Title", "Category", "Amount", "Payment Method", "Note"])
    rows = [
        (e["date"], "Expense", e["title"], e["category"], e["amount"], e["payment_method"], e["note"])
        for e in data["expenses"]
    ] + [
        (i["date"], "Income", i["title"], i["source"], i["amount"], "", i["note"])
        for i in data["income"]
    ]
    for row in sorted(rows, key=lambda r: r[0], reverse=True):
        writer.writerow([row[0].strftime("%d %b %Y"), *[safe_cell(v) for v in row[1:]]])
    # Excel needs the byte-order mark to read ₹ and Indian names correctly.
    return out.getvalue().encode("utf-8-sig")
