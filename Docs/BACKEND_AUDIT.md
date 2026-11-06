# Backend Audit and Review, 6 Nov 2026

**What the backend does:** it's the server for Flux, a personal finance app for India. It stores users' money records, runs scheduled jobs for billing and reminders, sends SMS and push notifications, and builds reports.

**Load assumed:** up to about 500 users on one Render process, as `render.yaml` and the launch checklist describe.

Part 1 is what I found in the code as it was. Part 2 is what I found reviewing my own changes afterwards. Part 3 is what's still open.

## Part 1: Audit of the existing code

Everything here is fixed, and each has a test.

### Must fix

1. **No scheduled job ever finished** (`scheduler_service.py`)
   - **What this is:** Three jobs bill subscriptions, add recurring expenses and send held-back notifications.
   - **Problem:** All three crashed on their first row with a `TypeError`, comparing dates with and without a time zone. So no subscription was ever charged.
   - **Fix:** Rewrote them in `app/background/jobs.py`, with tests on data shaped like production's.
   - **If we'd skipped it:** Billing, recurring expenses and reminders silently never happen.

2. **Login sent password hashes to the app** (`routers/auth.py`)
   - **What this is:** Login and Google sign-in return the user's details.
   - **Problem:** They returned the whole database record, including the password and PIN hashes.
   - **Fix:** They now return only the fields listed in `UserResponse`.
   - **If we'd skipped it:** Hashes appear in any network log, and with only 10,000 possible 4-digit PINs, a PIN hash can be cracked in minutes.

3. **Restoring a deleted expense crashed** (`routers/expenses.py`)
   - **What this is:** Expenses are created with a `wallet_id`.
   - **Problem:** The model had no such field, so it was silently dropped. Restore and the recurring job then crashed reading it.
   - **Fix:** Added the field.
   - **If we'd skipped it:** Recently Deleted can't work.

4. **Any signed-in user could hang the server** (`routers/subscriptions.py`)
   - **What this is:** Custom subscriptions repeat every N days.
   - **Problem:** `cycle_days: -1` made the next-date loop run forever, freezing the single server process for everyone.
   - **Fix:** `cycle_days` must be 1 or more.
   - **If we'd skipped it:** One request takes the whole service down.

5. **Budgets didn't work on default categories** (`routers/categories.py`)
   - **What this is:** Each category can have a monthly budget.
   - **Problem:** Default categories are one shared record, so setting a budget on Food returned 404. Letting it through would have shown one user's budget to everyone.
   - **Fix:** Budgets now live on the user.
   - **If we'd skipped it:** Budgets only work on custom categories.

6. **Tapping a notification did nothing** (`services/notification_service.py`)
   - **What this is:** The app routes taps using the push's `type`.
   - **Problem:** The server never sent `type`, so the app's handler returned straight away.
   - **Fix:** Every push now carries `type` and the related ids.
   - **If we'd skipped it:** No deep links, whatever the app does.

7. **The Trends tab and category detail always crashed** (`routers/analytics.py`)
   - **What this is:** Analytics screens work out days elapsed this month.
   - **Problem:** Same time-zone mistake as finding 1, so both returned 500 on every call.
   - **Fix:** Fixed, with route-level tests.
   - **If we'd skipped it:** Those screens never load.

8. **The server would run with a public signing key** (`core/config.py`)
   - **What this is:** Login tokens are signed with `JWT_SECRET_KEY`.
   - **Problem:** If the env var was missing, it used a default written in the code, so anyone could forge a login.
   - **Fix:** It refuses to start in production without a real key.
   - **If we'd skipped it:** One missed setting exposes every account.

### Should fix

9. **Bad ids returned 500** (`main.py`): a malformed id now returns 422.
10. **Backdated expenses counted in the wrong month** (`services/wallet_service.py`): wallet entries always used today's date, so a March expense typed in May counted in May. They now use the expense's date.
11. **Failures showed a wrong balance** (`services/wallet_service.py`): if a calculation failed, it showed the opening balance as if nothing was wrong. Errors now surface.
12. **Home and Analytics disagreed on "spent"** (`services/wallet_service.py`): Home counted lending and adjustments as spending. Both now match.
13. **Non-default wallets showed the wrong history** (`routers/wallet.py`): `wallet_id` was ignored. It's now used and ownership is checked.
14. **Subscriptions without auto-deduct got stuck** (`background/jobs.py`): their billing date never moved forward, so reminders stopped for good.
15. **FCM blocked the server and missed dead tokens** (`services/fcm_service.py`): sends ran on the main thread, and the stale-token check looked for error codes that no longer exist.
16. **The health check leaked and overspent** (`routers/health.py`): connection errors were public, and every Render check used up Upstash commands.
17. **OTPs could be guessed** (`services/otp_service.py`): unlimited tries from different IPs. Codes now die after 5 wrong guesses. OTPs also no longer print to production logs.
18. **PDF printed ₹ as a black box** (`services/pdf_export_service.py`): the built-in fonts have no rupee sign, so it now prints "Rs."
19. **Spreadsheet formula injection** (`services/excel_export_service.py`): a title like `=HYPERLINK(...)` ran as a formula when opened. Such text is now escaped.
20. **Google sign-in kept a stranger's password on an account** (`routers/auth.py`): someone could register another person's email with a password. It couldn't log in, because login needs a verified email, so this wasn't a takeover. But it stayed on the account after the real owner signed in with Google. It's now removed, and the account is marked verified.

### Lean

The cleanup commit deleted about 3,200 lines and added about 1,700, most of it the rewritten jobs and new tests. It removed 8 dependencies and these: the APScheduler fallback, Celery settings, the QStash publish client, email export, dead schemas, redundant scripts and unused settings. `authlib`, `pyotp`, `apscheduler`, `google-cloud-vision` and `python-dotenv` are gone from `requirements.txt`, and test tools moved to `requirements-dev.txt`.

A clean install in a new virtual environment imports and starts correctly.

## Part 2: Review of my own changes

All fixed. Each has a test in `tests/test_review_regressions.py` that failed first.

**Must fix**

1. **Scheduled money arrived a day late** (`background/jobs.py`). Dates keep the time they were entered, but the job compared them with the time it ran, at 00:00 UTC. Salary due on the 1st at 10:00 waited until the 2nd.
2. **Editing a recurring salary skipped a month** (`routers/income.py`). Edit forms send the schedule back unchanged, and each save moved the next date on.
3. **The PIN lockout could be outrun** (`services/pin_service.py`). Requests sent together all read the same count and saved it back, so most wrong guesses weren't counted. It now uses an atomic increment.
4. **Statements with a "Particulars" column lost their descriptions** (`services/statement_parser.py`). Cleaning "Rs" out of headers also cut it from that word, leaving "particula".
5. **Statement lines with a time in the date were dropped** (`services/statement_parser.py`), such as `05/10/2026 14:32:11`.
6. **Adverts counted as transactions** (`services/sms_parser.py`), such as "Flat Rs 200 cashback on your next recharge".

**Should fix**

7. **Editing a paused trial restarted it** (`routers/subscriptions.py`).
8. **A bad month or a corrupt bill image returned 500** (`routers/analytics.py`, `services/cloudinary_service.py`). Both now return a clear error.
9. **`verify-email` showed whether an account exists** (`routers/auth.py`).
10. **Statement preview compared every line with every expense** (`services/import_service.py`). It now looks up by amount.

## Part 3: Still open

These are not fixed.

1. **Register still reveals that an email is taken.** Hiding it would need a different sign-up flow, so the other endpoints hiding it only helps partly.
2. **Deleting a contact deletes their ledger entries** (`routers/contacts.py`). The PRD says to archive them. The wallet keeps the money movement, so history loses its reason.
3. **Two alerts can slip through together.** If two expenses save at the same instant, the once-only check can pass twice, and the user gets two notifications. No money is affected.
4. **The PDF has no chart image**, which PRD 4.7.2 asks for. It has the summary, top categories and transactions.
5. **PDF and old `.xls` statements aren't supported.** Many Indian banks offer PDF by default, so users may need to choose CSV or XLSX.
6. **SMS text goes to the server to be read.** It isn't stored or logged, but it must be declared to Play and in your privacy policy.

## What couldn't be checked

- **Real MongoDB:** tests use an in-memory stand-in, so a query that behaves differently on Atlas wouldn't show up.
- **Real outside services:** Twilio, FCM, Cloudinary, Google Vision, Upstash and QStash have only been tested with stand-ins.
- **Bank formats:** SMS and statement samples follow the formats banks are known to use, but they aren't messages from real accounts.
- **Client IP headers on Render:** see the check in `Docs/LAUNCH_CHECKLIST.md`.
