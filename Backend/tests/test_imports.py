"""SMS detection and statement import, using message and file formats real banks send."""
from __future__ import annotations

from datetime import datetime, timedelta, timezone
from io import BytesIO

import pytest
from openpyxl import Workbook

from app.models import Expense, ExpenseCategory, IncomeEntry, Wallet, WalletTransaction
from app.services.sms_parser import parse_sms
from app.services.statement_parser import StatementError, parse_statement

RECEIVED = datetime(2026, 11, 5, 14, 30)


def _parse(sender, body, received=RECEIVED):
    return parse_sms(sender, body, received)


# ── SMS: real-world transaction messages ────────────────────────────────


@pytest.mark.parametrize(
    "sender, body, kind, amount, merchant, last4, method",
    [
        (
            "VM-HDFCBK",
            "Sent Rs.649.00 from HDFC Bank A/C *1234 to swiggy.in@axisbank on 05/11/26. Ref 531234567890. Not You? Call 18002586161",
            "expense", 649.0, "Swiggy", "1234", "upi",
        ),
        (
            "AD-HDFCBK-S",
            "Rs.2,500.00 debited from a/c **5678 on 05-11-26 to VPA netflix@ybl (UPI Ref No 412345678901). Avl Bal Rs 12,340.50",
            "expense", 2500.0, "Netflix", "5678", "upi",
        ),
        (
            "BP-ICICIB",
            "ICICI Bank Acct XX234 debited for Rs 1,250.00 on 05-Nov-26; AMAZON credited. UPI:412312341234. Call 18002662 for dispute.",
            "expense", 1250.0, None, "234", "upi",
        ),
        (
            "JD-SBIINB",
            "Dear Customer, Your A/C XXXXX1111 has been credited by Rs.50,000.00 on 05Nov26 by NEFT from ACME PVT LTD. Avl Bal Rs.75,000.00 -SBI",
            "income", 50000.0, "Acme Pvt Ltd", "1111", "netbanking",
        ),
        (
            "AX-AXISBK",
            "INR 899.00 spent on Axis Bank Card no. XX4321 at AMAZON PAY on 05-11-26. Avl Limit: INR 45000.",
            "expense", 899.0, "Amazon Pay", "4321", "card",
        ),
        (
            "VK-KOTAKB",
            "Rs 3000 withdrawn from your a/c xx9999 at ATM on 05-11-2026. Bal Rs 500.",
            "expense", 3000.0, "Atm", "9999", "cash",
        ),
        (
            "TM-PAYTMB",
            "You have received Rs.300.00 from Rohan via Paytm UPI. Ref 998877665544",
            "income", 300.0, "Rohan", None, "upi",
        ),
        (
            "VM-AMZNIN",
            "Refund of Rs 499.00 for your Amazon order has been credited to your card ending 1234.",
            "income", 499.0, None, "1234", "card",
        ),
    ],
)
def test_transaction_sms_are_read_correctly(sender, body, kind, amount, merchant, last4, method):
    parsed = _parse(sender, body)
    assert parsed.is_transaction, parsed.reason
    assert parsed.type == kind
    assert parsed.amount == amount
    assert parsed.account_last4 == last4
    assert parsed.payment_method == method
    if merchant:
        assert parsed.merchant == merchant
    assert parsed.external_id and len(parsed.external_id) == 64


@pytest.mark.parametrize(
    "sender, body, reason",
    [
        ("VM-HDFCBK", "123456 is your OTP for a txn of Rs 500 at Amazon. Valid for 10 mins.", "otp"),
        ("VM-HDFCBK", "Your transaction of Rs 500 at Amazon has failed. Rs 500 will be refunded.", "not_a_completed_transaction"),
        ("AD-HDFCBK", "Your EMI of Rs 5,000 will be debited on 10-Nov-26. Keep balance ready.", "not_a_completed_transaction"),
        ("AD-SBICRD", "Your SBI Card statement is generated. Total Amount Due: Rs 12,000. Min Amt Due: Rs 600. Due Date 20-Nov-26.", "not_a_completed_transaction"),
        ("VM-PAYTMB", "Rohan has requested Rs 500 from you on Paytm UPI. Tap to approve.", "not_a_completed_transaction"),
        ("VM-HDFCBK", "Congratulations! You are pre-approved for a personal loan of Rs 5,00,000. Apply now.", "promotional"),
        ("VM-HDFCBK", "Your account balance is Rs 12,000 as on 05-Nov.", "no_transaction_found"),
        ("VM-HDFCBK", "Your account was debited.", "no_amount"),
        # A friend texting this must never create an expense.
        ("+919876543210", "Rs 500 debited from your a/c at Swiggy", "not_a_business_sender"),
        ("9876543210", "Rs 500 debited from your a/c at Swiggy", "not_a_business_sender"),
    ],
)
def test_non_transactions_are_ignored(sender, body, reason):
    parsed = _parse(sender, body)
    assert parsed.is_transaction is False
    assert parsed.reason == reason


def test_the_bank_is_not_mistaken_for_the_merchant():
    parsed = _parse("VM-HDFCBK", "Rs 500 debited from HDFC Bank a/c xx1234 to DOMINOS PIZZA on 03-11-26.")
    assert parsed.merchant == "Dominos Pizza"


def test_balance_is_not_mistaken_for_the_amount():
    parsed = _parse("VM-HDFCBK", "Avl Bal Rs 12,000.00 after Rs 500.00 debited from a/c xx1234.")
    assert parsed.amount == 500.0


def test_date_in_the_message_is_used_when_believable():
    assert _parse("VM-HDFCBK", "Rs 500 debited from a/c xx1234 on 03-11-26.").date == datetime(2026, 11, 3)
    assert _parse("VM-HDFCBK", "Rs 500 debited from a/c xx1234 on 03-Nov-2026.").date == datetime(2026, 11, 3)
    # Same day keeps the arrival time; nonsense or future dates fall back to arrival.
    assert _parse("VM-HDFCBK", "Rs 500 debited from a/c xx1234 on 05-11-26.").date == RECEIVED
    assert _parse("VM-HDFCBK", "Rs 500 debited from a/c xx1234 on 45-13-26.").date == RECEIVED
    assert _parse("VM-HDFCBK", "Rs 500 debited from a/c xx1234 on 05-11-29.").date == RECEIVED


def test_fingerprint_matches_the_same_payment_only():
    a = _parse("VM-HDFCBK", "Rs 500 debited from a/c xx1234. Ref 111222333444")
    # The same payment reported through another DLT route has the same reference.
    b = _parse("AD-HDFCBK-S", "INR 500 debited from a/c xx1234. Ref 111222333444", RECEIVED + timedelta(minutes=2))
    other = _parse("VM-HDFCBK", "Rs 500 debited from a/c xx1234. Ref 999888777666")
    assert a.external_id == b.external_id != other.external_id

    # No reference: two equal payments minutes apart stay separate.
    first = _parse("VM-HDFCBK", "Rs 100 debited from a/c xx1234")
    second = _parse("VM-HDFCBK", "Rs 100 debited from a/c xx1234", RECEIVED + timedelta(minutes=5))
    assert first.external_id != second.external_id


# ── SMS: API ────────────────────────────────────────────────────────────

SWIGGY_SMS = {
    "sender": "VM-HDFCBK",
    "body": "Sent Rs.649.00 from HDFC Bank A/C *1234 to swiggy.in@axisbank. Ref 531234567890.",
    "received_at": datetime.now(timezone.utc).isoformat(),
}


async def test_sms_parse_suggests_a_category_and_stores_nothing(api, account):
    r = await api.post("/v1/imports/sms/parse", json=SWIGGY_SMS)
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["is_transaction"] is True
    assert (body["type"], body["amount"], body["title"]) == ("expense", 649.0, "Swiggy")
    assert body["suggested_category"] == "Food"
    assert body["already_imported"] is False
    assert await Expense.find_one({"user_id": account[0].id}) is None


async def test_sms_parse_reports_non_transactions(api, account):
    r = await api.post("/v1/imports/sms/parse", json={**SWIGGY_SMS, "body": "123456 is your OTP"})
    assert r.json() == {"is_transaction": False, "reason": "otp"}


async def test_sms_added_once_even_if_committed_twice(api, account, pushes):
    account[1].initial_balance_set_at = datetime(2026, 1, 1, tzinfo=timezone.utc)
    await account[1].save()
    parsed = (await api.post("/v1/imports/sms/parse", json=SWIGGY_SMS)).json()
    commit = {"source": "sms", "items": [{
        "type": parsed["type"], "title": parsed["title"], "amount": parsed["amount"],
        "date": parsed["date"], "category_id": parsed["suggested_category_id"],
        "payment_method": parsed["payment_method"], "external_id": parsed["external_id"],
    }]}

    r = await api.post("/v1/imports/commit", json=commit)
    assert r.status_code == 200, r.text
    assert r.json() == {"created_expenses": 1, "created_income": 0, "skipped_duplicates": 0}

    again = await api.post("/v1/imports/commit", json=commit)
    assert again.json() == {"created_expenses": 0, "created_income": 0, "skipped_duplicates": 1}

    expense = await Expense.find_one({"user_id": account[0].id})
    assert expense.source == "sms" and expense.payment_method.value == "upi"
    assert (await api.post("/v1/imports/sms/parse", json=SWIGGY_SMS)).json()["already_imported"] is True
    assert (await api.get("/v1/wallet")).json()[0]["balance"] == 10000.0 - 649.0


# ── Statements: file formats ────────────────────────────────────────────

HDFC_CSV = """HDFC BANK Ltd.,,,,,,
Account No : 50100123456789,,,,,,
Statement From : 01/10/2026 To : 31/10/2026,,,,,,
,,,,,,
Date,Narration,Chq./Ref.No.,Value Dt,Withdrawal Amt.,Deposit Amt.,Closing Balance
05/10/26,UPI-SWIGGY-SWIGGY@ICICI-ICIC0DC0099-123456,0000123456,05/10/26,649.00,,"1,24,351.00"
07/10/26,NEFT CR-ACME PVT LTD-SALARY OCT,0000123457,07/10/26,,"1,50,000.00","2,74,351.00"
09/10/26,POS 416021XXXXXX1234 AMAZON PAY INDIA,0000123458,09/10/26,"1,299.50",,"2,73,051.50"
,,,,,,
Closing balance,,,,,,"2,73,051.50"
"""

SINGLE_AMOUNT_CSV = """Txn Date,Description,Amount,Dr/Cr,Balance
2026-10-05,ATM WDL MUMBAI,2000.00,DR,8000.00
2026-10-06,INTEREST CREDIT,45.50,CR,8045.50
"""

SIGNED_CSV = """Date;Details;Amount (INR)
05-Oct-2026;Airtel Recharge;-299.00
06-Oct-2026;Refund;100.00
"""


def _hdfc_rows():
    return [i for i in parse_statement("hdfc.csv", HDFC_CSV.encode())]


def test_statement_with_preamble_and_separate_debit_credit_columns():
    rows = _hdfc_rows()
    assert len(rows) == 3  # preamble, blank lines and the closing balance are skipped

    swiggy, salary, amazon = rows
    assert (swiggy["type"], swiggy["amount"], swiggy["title"]) == ("expense", 649.0, "Swiggy")
    assert swiggy["payment_method"] == "upi"
    assert swiggy["date"] == datetime(2026, 10, 5)
    assert (salary["type"], salary["amount"]) == ("income", 150000.0)  # 1,50,000.00
    assert salary["payment_method"] == "netbanking"
    assert (amazon["amount"], amazon["payment_method"]) == (1299.5, "card")
    assert "Amazon Pay India" in amazon["title"]


def test_statement_with_one_amount_column_and_a_type_column():
    atm, interest = parse_statement("s.csv", SINGLE_AMOUNT_CSV.encode())
    assert (atm["type"], atm["amount"], atm["payment_method"]) == ("expense", 2000.0, "cash")
    assert (interest["type"], interest["amount"]) == ("income", 45.5)


def test_statement_with_signed_amounts_and_semicolons():
    recharge, refund = parse_statement("s.csv", SIGNED_CSV.encode())
    assert (recharge["type"], recharge["amount"]) == ("expense", 299.0)
    assert recharge["date"] == datetime(2026, 10, 5)
    assert (refund["type"], refund["amount"]) == ("income", 100.0)


def test_statement_xlsx_with_real_dates_and_numbers():
    wb = Workbook()
    ws = wb.active
    ws.append(["State Bank of India"])
    ws.append(["Txn Date", "Description", "Debit", "Credit", "Balance"])
    ws.append([datetime(2026, 10, 5), "UPI/DR/123456/ZOMATO/HDFC", 450.0, None, 1000.0])
    ws.append([datetime(2026, 10, 6), "SALARY", None, 90000.0, 91000.0])
    out = BytesIO()
    wb.save(out)

    zomato, salary = parse_statement("sbi.xlsx", out.getvalue())
    assert (zomato["type"], zomato["amount"], zomato["title"]) == ("expense", 450.0, "Zomato")
    assert (salary["type"], salary["amount"]) == ("income", 90000.0)


def test_identical_lines_on_one_statement_are_separate_payments():
    csv_text = "Date,Narration,Debit,Credit\n05/10/2026,TEA,20,\n05/10/2026,TEA,20,\n"
    first, second = parse_statement("s.csv", csv_text.encode())
    assert first["external_id"] != second["external_id"]
    # Importing the same file again gives the same fingerprints.
    again = parse_statement("s.csv", csv_text.encode())
    assert [i["external_id"] for i in again] == [first["external_id"], second["external_id"]]


@pytest.mark.parametrize(
    "name, content, message",
    [
        ("s.pdf", b"%PDF", "PDF couldn't be read"),
        ("s.xls", b"\xd0\xcf\x11\xe0garbage", "Excel file couldn't be read"),
        ("s.xlsx", b"not a zip", "couldn't be read"),
        ("s.csv", b"Name,Age\nA,1\n", "date and amount"),
        ("s.csv", b"Date,Amount\n", "No transactions"),
    ],
)
def test_bad_statement_files_give_a_clear_message(name, content, message):
    with pytest.raises(StatementError, match=message):
        parse_statement(name, content)


def test_statement_over_the_size_limit_is_refused():
    with pytest.raises(StatementError, match="5 MB"):
        parse_statement("s.csv", b"x" * (5 * 1024 * 1024 + 1))


# ── Statements: API ─────────────────────────────────────────────────────


async def _preview(api):
    r = await api.post(
        "/v1/imports/statement/preview", files={"file": ("hdfc.csv", HDFC_CSV.encode(), "text/csv")}
    )
    assert r.status_code == 200, r.text
    return r.json()


def _commit_body(items, source="statement"):
    return {"source": source, "items": [
        {
            "type": i["type"], "title": i["title"], "amount": i["amount"], "date": i["date"],
            "category_id": i["suggested_category_id"], "payment_method": i["payment_method"],
            "note": i["note"], "external_id": i["external_id"],
        }
        for i in items
    ]}


async def test_statement_preview_suggests_categories_and_saves_nothing(api, account):
    body = await _preview(api)
    assert body["summary"] == {
        "total": 3, "expenses": 2, "income": 1, "already_imported": 0, "possible_duplicates": 0,
    }
    by_title = {i["title"]: i for i in body["items"]}
    assert by_title["Swiggy"]["suggested_category"] == "Food"
    assert body["items"][1]["suggested_category"] is None  # income has no category
    assert await Expense.find_one({"user_id": account[0].id}) is None


async def test_statement_commit_then_preview_again_marks_lines_as_imported(api, account, pushes):
    user, wallet = account
    wallet.initial_balance_set_at = datetime(2026, 1, 1, tzinfo=timezone.utc)
    await wallet.save()
    body = await _preview(api)

    r = await api.post("/v1/imports/commit", json=_commit_body(body["items"]))
    assert r.status_code == 200, r.text
    assert r.json() == {"created_expenses": 2, "created_income": 1, "skipped_duplicates": 0}

    assert await Expense.find({"user_id": user.id, "source": "statement"}).count() == 2
    assert await IncomeEntry.find({"user_id": user.id, "source_type": "statement"}).count() == 1
    balance = (await api.get("/v1/wallet")).json()[0]["balance"]
    assert balance == 10000.0 - 649.0 - 1299.5 + 150000.0

    assert (await _preview(api))["summary"]["already_imported"] == 3
    again = await api.post("/v1/imports/commit", json=_commit_body(body["items"]))
    assert again.json()["skipped_duplicates"] == 3


async def test_lines_older_than_the_opening_balance_dont_move_it(api, account, pushes):
    # The opening balance already includes them, so debiting would count them twice.
    user, wallet = account
    wallet.initial_balance_set_at = datetime(2026, 10, 8, tzinfo=timezone.utc)
    await wallet.save()
    body = await _preview(api)
    await api.post("/v1/imports/commit", json=_commit_body(body["items"]))

    assert await Expense.find({"user_id": user.id}).count() == 2  # all kept for analytics
    assert (await api.get("/v1/wallet")).json()[0]["balance"] == 10000.0 - 1299.5  # only 09/10


async def test_preview_warns_about_an_expense_probably_typed_by_hand(api, account, pushes):
    user, _ = account
    food = await ExpenseCategory.find_one(ExpenseCategory.name == "Food")
    await api.post("/v1/expenses", json={
        "title": "Dinner", "amount": 649.0, "category_id": str(food.id),
        "date": "2026-10-05T20:00:00", "payment_method": "upi",
    })
    items = (await _preview(api))["items"]
    swiggy = next(i for i in items if i["title"] == "Swiggy")
    assert swiggy["possible_duplicate"] is True
    assert next(i for i in items if i["amount"] == 1299.5)["possible_duplicate"] is False


async def test_bad_upload_returns_the_friendly_message(api, account):
    r = await api.post("/v1/imports/statement/preview", files={"file": ("s.pdf", b"%PDF", "application/pdf")})
    assert r.status_code == 422 and "PDF couldn't be read" in r.json()["detail"]


async def test_commit_validates_items_and_ignores_someone_elses_category(api, account, pushes):
    base = {
        "type": "expense", "title": "x", "amount": 5.0, "date": "2026-11-01T00:00:00",
        "external_id": "a" * 64,
    }
    for bad in ({"amount": -1}, {"external_id": "short"}, {"type": "transfer"}):
        r = await api.post("/v1/imports/commit", json={"source": "statement", "items": [{**base, **bad}]})
        assert r.status_code == 422, bad
    assert (await api.post("/v1/imports/commit", json={"source": "statement", "items": []})).status_code == 422

    stranger_category = "65e3b1234567890123456789"
    r = await api.post(
        "/v1/imports/commit",
        json={"source": "statement", "items": [{**base, "category_id": stranger_category}]},
    )
    assert r.status_code == 200, r.text
    other = await ExpenseCategory.find_one(ExpenseCategory.name == "Other")
    assert (await Expense.find_one({"external_id": "a" * 64})).category_id == other.id


async def test_commit_without_a_wallet_says_so(api, account):
    user, wallet = account
    await wallet.delete()
    r = await api.post("/v1/imports/commit", json={"source": "sms", "items": [{
        "type": "income", "title": "x", "amount": 5.0, "date": "2026-11-01T00:00:00", "external_id": "b" * 64,
    }]})
    assert r.status_code == 422 and "wallet" in r.json()["detail"]


async def test_restoring_an_old_imported_expense_leaves_the_balance_alone(api, account, pushes):
    user, wallet = account
    wallet.initial_balance_set_at = datetime(2026, 11, 1, tzinfo=timezone.utc)
    await wallet.save()
    await api.post("/v1/imports/commit", json={"source": "statement", "items": [{
        "type": "expense", "title": "Old", "amount": 100.0, "date": "2026-10-01T00:00:00",
        "external_id": "c" * 64,
    }]})
    expense = await Expense.find_one({"external_id": "c" * 64})

    await api.delete(f"/v1/expenses/{expense.id}")
    assert (await api.post(f"/v1/expenses/{expense.id}/restore")).status_code == 200
    assert (await api.get("/v1/wallet")).json()[0]["balance"] == 10000.0


async def test_saving_from_the_sms_form_cant_add_the_same_message_twice(api, account, pushes):
    food = await ExpenseCategory.find_one(ExpenseCategory.name == "Food")
    body = {
        "title": "Swiggy", "amount": 649.0, "category_id": str(food.id),
        "date": datetime.now(timezone.utc).isoformat(), "payment_method": "upi",
        "external_id": "d" * 64,
    }
    first = await api.post("/v1/expenses", json=body)
    assert first.status_code == 201 and first.json()["source"] == "sms"
    assert (await api.post("/v1/expenses", json=body)).status_code == 409
