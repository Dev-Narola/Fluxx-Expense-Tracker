"""Statements as banks really send them: PDFs (ruled, unruled, locked), HTML and XML
files named .xls, files with no header, and dates and amounts written the US or EU way."""
from io import BytesIO

import pytest
from reportlab.lib import colors, pdfencrypt
from reportlab.lib.pagesizes import A4
from reportlab.platypus import SimpleDocTemplate, Table, TableStyle

from app.services.statement_parser import StatementError, StatementPasswordError, parse_statement

ROWS = [
    ["Date", "Narration", "Chq./Ref.No.", "Withdrawal Amt.", "Deposit Amt.", "Closing Balance"],
    ["01/12/26", "UPI-SWIGGY-swiggy@ybl-12345", "0000123", "450.00", "", "9,550.00"],
    ["02/12/26", "NEFT CR-SALARY ACME LTD", "0000124", "", "50,000.00", "59,550.00"],
]


def _pdf(rows=ROWS, *, ruled=True, password=None, pages=1) -> bytes:
    buf = BytesIO()
    encrypt = pdfencrypt.StandardEncryption(password, canPrint=1) if password else None
    doc = SimpleDocTemplate(buf, pagesize=A4, encrypt=encrypt)
    story = []
    for _ in range(pages):
        table = Table(rows)
        if ruled:
            table.setStyle(TableStyle([("GRID", (0, 0), (-1, -1), 0.5, colors.black)]))
        story.append(table)
    doc.build(story)
    return buf.getvalue()


def _summary(items):
    return [(i["type"], i["title"], i["amount"], i["date"].strftime("%Y-%m-%d")) for i in items]


EXPECTED = [
    ("expense", "Swiggy", 450.0, "2026-12-01"),
    ("income", "NEFT CR-SALARY ACME LTD", 50000.0, "2026-12-02"),
]


@pytest.mark.parametrize("ruled", [True, False])
def test_pdf_statement_with_and_without_table_lines(ruled):
    assert _summary(parse_statement("hdfc.pdf", _pdf(ruled=ruled))) == EXPECTED


def test_pdf_named_anything_is_still_read_as_a_pdf():
    assert _summary(parse_statement("download.xls", _pdf())) == EXPECTED


def test_locked_pdf_asks_for_the_password_and_opens_with_it():
    locked = _pdf(password="RAHU0101")
    with pytest.raises(StatementPasswordError) as missing:
        parse_statement("s.pdf", locked)
    assert missing.value.code == "password_required"
    with pytest.raises(StatementPasswordError) as wrong:
        parse_statement("s.pdf", locked, password="nope")
    assert wrong.value.code == "password_incorrect"
    assert _summary(parse_statement("s.pdf", locked, password="RAHU0101")) == EXPECTED


def test_unruled_pdf_keeps_a_wrapped_narration_together():
    rows = ROWS[:2] + [["", "ref 998877 Bengaluru", "", "", "", ""]] + ROWS[2:]
    items = parse_statement("s.pdf", _pdf(rows, ruled=False))
    assert items[0]["note"] == "UPI-SWIGGY-swiggy@ybl-12345 ref 998877 Bengaluru"
    assert len(items) == 2


def test_header_repeated_on_every_page_is_not_a_transaction():
    items = parse_statement("s.pdf", _pdf(pages=3))
    assert len(items) == 6  # 2 lines x 3 pages; identical lines count separately


def test_scanned_pdf_says_to_download_text_instead():
    buf = BytesIO()
    doc = SimpleDocTemplate(buf, pagesize=A4)
    doc.build([Table([[""]])])
    with pytest.raises(StatementError, match="scanned picture"):
        parse_statement("s.pdf", buf.getvalue())


def test_html_table_named_xls_is_read():
    html = (
        "<html><body><p>Account statement</p><table>"
        "<tr><th>Txn Date</th><th>Description</th><th>Debit</th><th>Credit</th><th>Balance</th></tr>"
        "<tr><td>01-12-2026</td><td>POS 4111XXXX BIG BAZAAR</td><td>1,299.50</td><td></td><td>8,700.50</td></tr>"
        "<tr><td>02-12-2026</td><td>IMPS refund</td><td></td><td>200.00</td><td>8,900.50</td></tr>"
        "</table></body></html>"
    ).encode()
    assert _summary(parse_statement("sbi.xls", html)) == [
        ("expense", "Big Bazaar", 1299.5, "2026-12-01"),
        ("income", "IMPS refund", 200.0, "2026-12-02"),
    ]


def test_excel_2003_xml_named_xls_is_read():
    xml = (
        '<?xml version="1.0"?><Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" '
        'xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet"><Worksheet ss:Name="S"><Table>'
        "<Row><Cell><Data>Date</Data></Cell><Cell><Data>Particulars</Data></Cell>"
        "<Cell><Data>Dr</Data></Cell><Cell><Data>Cr</Data></Cell></Row>"
        '<Row><Cell><Data>03/12/2026</Data></Cell><Cell><Data>ATM WDL</Data></Cell>'
        "<Cell><Data>2000</Data></Cell></Row>"
        '<Row><Cell><Data>04/12/2026</Data></Cell><Cell><Data>Interest</Data></Cell>'
        '<Cell ss:Index="4"><Data>12.40</Data></Cell></Row>'
        "</Table></Worksheet></Workbook>"
    ).encode()
    items = parse_statement("axis.xls", xml)
    assert _summary(items) == [("expense", "ATM WDL", 2000.0, "2026-12-03"), ("income", "Interest", 12.4, "2026-12-04")]
    assert items[0]["payment_method"] == "cash"


def test_us_statement_with_no_header_and_month_first_dates():
    # Wells Fargo's CSV: date, amount, "*", check number, description. No header.
    csv = b'"12/15/2026","-45.10","*","","STARBUCKS #123"\n"12/16/2026","2500.00","*","","PAYROLL ACME"\n'
    assert _summary(parse_statement("wf.csv", csv)) == [
        ("expense", "STARBUCKS #123", 45.1, "2026-12-15"),
        ("income", "PAYROLL ACME", 2500.0, "2026-12-16"),
    ]


def test_ambiguous_dates_follow_the_users_country():
    csv = b"Date,Description,Amount\n03/04/2026,Coffee,-4.50\n05/06/2026,Book,-12.00\n"
    assert parse_statement("s.csv", csv)[0]["date"].month == 4  # 3 April
    assert parse_statement("s.csv", csv, month_first=True)[0]["date"].month == 3  # March 4


def test_european_amounts_with_decimal_commas():
    csv = "Buchungstag;Verwendungszweck;Betrag\n01.12.2026;REWE Markt;-1.234,56\n02.12.2026;Gehalt;2.500,00\n"
    csv = csv.replace("Buchungstag", "Date").replace("Verwendungszweck", "Description").replace("Betrag", "Amount")
    assert _summary(parse_statement("n26.csv", csv.encode())) == [
        ("expense", "REWE Markt", 1234.56, "2026-12-01"),
        ("income", "Gehalt", 2500.0, "2026-12-02"),
    ]


async def test_locked_pdf_over_the_api_needs_the_password(api, account):
    locked = _pdf(password="secret")
    r = await api.post("/v1/imports/statement/preview", files={"file": ("s.pdf", locked, "application/pdf")})
    assert r.status_code == 422
    assert r.json()["detail"]["code"] == "password_required"
    r = await api.post(
        "/v1/imports/statement/preview",
        files={"file": ("s.pdf", locked, "application/pdf")},
        data={"password": "secret"},
    )
    assert r.status_code == 200, r.text
    assert r.json()["summary"]["total"] == 2
