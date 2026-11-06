"""The PDF report: balance summary, top categories and a transaction table."""
from __future__ import annotations

from io import BytesIO
from typing import Any, Dict, List

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

_TOP_CATEGORIES = 5
_MAX_TITLE_CHARS = 32
_TABLE_STYLE = TableStyle([
    ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#D9D9D9")),
    ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
    ("FONTSIZE", (0, 0), (-1, -1), 9),
    ("GRID", (0, 0), (-1, -1), 0.5, colors.grey),
    ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
])


def format_inr(amount: float) -> str:
    """Indian digit grouping: 1234567.5 -> 12,34,567.50."""
    whole, _, cents = f"{abs(amount):.2f}".partition(".")
    head, tail = whole[:-3], whole[-3:]
    groups = []
    while head:
        groups.insert(0, head[-2:])
        head = head[:-2]
    grouped = ",".join(groups + [tail])
    return f"{'-' if amount < 0 else ''}{grouped}.{cents}"


def _money(amount: float) -> str:
    # "Rs." because the built-in PDF fonts have no rupee sign: ₹ prints as a black box.
    return f"Rs. {format_inr(amount)}"


def _clip(text: str) -> str:
    return text if len(text) <= _MAX_TITLE_CHARS else f"{text[:_MAX_TITLE_CHARS - 3]}..."


def build_pdf(data: Dict[str, Any], period: str) -> bytes:
    styles = getSampleStyleSheet()
    elements: List[Any] = [
        Paragraph("<b>Flux Report</b>", styles["Title"]),
        Paragraph(f"Period: {period}", styles["Normal"]),
        Spacer(1, 16),
        Table(
            [
                ["Total Income", "Total Spent", "Net"],
                [
                    _money(data["total_income"]),
                    _money(data["total_spent"]),
                    _money(data["total_income"] - data["total_spent"]),
                ],
            ],
            colWidths=[160, 160, 160],
            style=_TABLE_STYLE,
        ),
        Spacer(1, 20),
    ]

    if data["categories"]:
        elements += [
            Paragraph("<b>Top Categories</b>", styles["Heading3"]),
            Table(
                [["Category", "Amount", "% of Spending"]]
                + [
                    [c["category"], _money(c["total"]), f"{c['percent']}%"]
                    for c in data["categories"][:_TOP_CATEGORIES]
                ],
                colWidths=[200, 140, 100],
                style=_TABLE_STYLE,
            ),
            Spacer(1, 20),
        ]

    rows = [
        (e["date"], e["title"], e["category"], "Expense", e["amount"], e["payment_method"])
        for e in data["expenses"]
    ] + [
        (i["date"], i["title"], i["source"], "Income", i["amount"], "-") for i in data["income"]
    ]
    rows.sort(key=lambda r: r[0], reverse=True)
    elements += [
        Paragraph("<b>Transactions</b>", styles["Heading3"]),
        Table(
            [["Date", "Title", "Category", "Type", "Amount", "Payment"]]
            + [
                [r[0].strftime("%d %b %Y"), _clip(r[1]), r[2], r[3], _money(r[4]), r[5]]
                for r in rows
            ],
            colWidths=[70, 200, 110, 60, 100, 80],
            repeatRows=1,
            style=_TABLE_STYLE,
        ),
    ]

    out = BytesIO()
    SimpleDocTemplate(
        out, pagesize=landscape(A4), rightMargin=30, leftMargin=30, topMargin=30, bottomMargin=30
    ).build(elements)
    return out.getvalue()
