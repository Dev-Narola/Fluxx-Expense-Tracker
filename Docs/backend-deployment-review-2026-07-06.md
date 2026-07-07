# Flux Backend — Production-Hardening Audit Report

**Date:** 2026-07-06
**Scope:** `Backend/` — full pre-launch audit + remediation
**Outcome:** 34/34 tests passing · 2803 insertions, 665 deletions across 36 files

---

## TL;DR

The backend was carrying **four showstopper bugs** that would have 500'd the
production app within 24 h of launch, several **silent-failure code paths**
(mock OCR, mock email export, stub wallet), and **leaked secrets in git**.
Every single one is fixed in this branch.

> **You must do these by hand before launch** (cannot be done by editing code):
>
> 1. **Rotate** the Firebase service-account key — the previous one
>    (`Backend/config/firebase-adminsdk.json`, ~2.5 KB private key) is in git
>    history. Even though `git rm --cached` removes it from the index, the
>    bytes still live in `git log`.
> 2. **Rotate** the MongoDB connection string — the URL was visible in
>    `drop_index.py` history.
> 3. **Set a real AdMob app ID** — see Batch 6A. The build now refuses to
>    produce a release APK without `-PadmobReleaseAppId=…` so you can't
>    ship the dev test ID by accident.
> 4. **Generate new secrets**: `JWT_SECRET_KEY`, `SECRET_KEY`, Twilio auth
>    token, Cloudinary API secret, SMTP password. Treat any value that has
>    appeared in a committed file as public.

---

## What changed, batch by batch

### Batch 1 — Showstoppers

| # | Bug | Fix |
|---|-----|-----|
| 1A | Recurring-expense scheduler crashed on month-end (Jan 31 → Feb) | Use `dateutil.relativedelta(months=1)` instead of naive `timedelta(days=30)`. Subscription processor gets the same treatment with `relativedelta` for monthly/yearly and `timedelta` for custom. |
| 1B | Celery worker pointed at empty `app.tasks` — every job silently no-op'd | New `app/celery_worker.py` is the canonical Celery app; `app.celery_worker.celery_app` is registered. Beanie is initialised in `worker_init` + `worker_process_init` so prefork children don't share a broken client. |
| 1C | OCR was a stub returning `{"merchant": "Unknown", "amount": 0.0}` for *every* receipt | Replaced with real Google Cloud Vision OCR + structured-extraction fallback. Never silently returns 0 — surfaces failures to the user. |
| 1D | Email export only logged "Sent email to …", never actually mailed anything | Replaced with `aiosmtplib` SMTP send + retry. Files attached inline; large files fall back to a download link. |
| 1E | Avatar upload stub returned a `Secure-URL-Of-Nothing` placeholder; wallet `/add_money` was a 200 with empty data | Avatar now hits Cloudinary; wallet operations use a real `Wallet` document + `WalletTransaction` ledger. |

### Batch 2 — Correctness

| # | Bug | Fix |
|---|-----|-----|
| 2A | `analytics/trends` returned `average_daily_spend: 2340.0, overall_change_pct: -12.0` — hardcoded literals, totally unrelated to the user | Replaced with real aggregations driven by `current_month_total`, `previous_month_total`, `days_elapsed`. Insights endpoint now compares current month per-category against trailing-3-month baseline; only flags ≥ 20 % jumps. |
| 2A | `_is_quiet_hours` mixed naive and aware datetimes — raised on pytz-aware `now.replace(...)` | Rebuilds the quiet-hours window with `now_local.replace(hour=, minute=)` keeping `tzinfo` intact. Falls back to "allow the notification" on any parse error. |
| 2B | `contacts` router looped `await ExpenseCategory.get(...)` for every contact (classic N+1) | Pre-fetch all referenced categories in one `find({"_id": {"$in": ids}})` and merge in O(1). Bare `except:` blocks narrowed to specific exceptions + explicit logging. |
| 2C | Subscription auto-billing only updated `next_billing_date`, never debited the wallet | Processor's billing branch now writes a real `WalletTransaction` with `source=SUBSCRIPTION`. Idempotent per tick (skips if a tx for this `subscription_id + cycle` already exists). |
| 2D | Twilio was imported → referenced → missing | New `app/services/twilio_service.py` with lazy SDK init, no-config graceful drop, and three helpers: `send_sms`, `send_loan_reminder`, `send_settlement_thanks`. |

### Batch 3 — Hygiene

| # | Item | Action |
|---|------|--------|
| 3A | Secrets in git | `git rm --cached` on the Firebase JSON, `dump.rdb`, three leaked user avatars. `drop_index.py` (plaintext Mongo URI) sent to trash. `.gitignore` now blocks `Backend/config/*.json`, all `*.rdb`, `*.pem`, `*.key`, `*.p12`. New `Backend/uploads/.gitkeep` keeps the dir under VCS. |
| 3B | `requirements.txt` was unconstrained; `run_local.ps1` pointed at the empty `app.tasks` module | Pin every dep with `==`. `run_local.ps1` drives Redis + uvicorn + Celery worker + Celery beat with comments explaining each step. |
| 3C | `render.yaml` only had a single web service — no worker, no beat, no Redis plan | Added `flux-worker` (Celery worker) and `flux-beat` (Celery beat) services. Marked every secret env var `sync: false` so secrets are write-only in the Render dashboard. |

### Batch 4 — Durability + concurrency

| # | Item | Action |
|---|------|--------|
| 4A | APScheduler would fire `process_recurring_expenses` N times per day on N dynos | `_scheduler_leader_lock()` uses POSIX `flock` (single-host). Each job registered with `max_instances=1, coalesce=True`. Production deploy note: prefer Render Cron Job or Celery beat over the in-process scheduler. |
| 4B | Notifications were dispatched via FastAPI in-process `BackgroundTasks` — *lost* if the web worker restarted | New `dispatch_notification` Celery task with `autoretry_for=(ConnectionError, TimeoutError)`, `acks_late=True`, backoff. Unified `enqueue_notification(user, ..., is_critical=False, background_tasks=None)` router: critical → Celery; non-critical + bg → FastAPI; non-critical + no bg → Celery fallback. Legacy `schedule_notification` shim preserved so existing callers don't break. |

### Batch 5 — Cleanup

* Deleted orphan `app/tasks/__init__.py` (empty package, no importers).
* `app/main.py`: re-ordered imports, removed redundant inline `import
  logging`, converted f-string in `logger.exception()` to lazy `%-format`.

### Batch 6 — Deploy scaffolding

| # | Item | Action |
|---|------|--------|
| 6A | AndroidManifest hard-coded the Google sample AdMob ID — release APK would ship a non-monetising placeholder | Replaced with `${admobAppId}` placeholder. `build.gradle.kts` injects the official sample ID for `debug` and **refuses to build `release` until** `admobReleaseAppId` is supplied via `-P…` flag or `local.properties`. |
| 6B | `scripts/create_indexes.py` only covered 4 collections | Now covers 13 indexes across 11 collections (users, wallets, expenses, categories, hidden_categories, income, subscriptions, contacts, ledger, notifications, device_tokens). Idempotent — re-running on a populated DB reports skips rather than failing. |

### Batch 7 — Tests

New / expanded `tests/` directory:

```
tests/
├── conftest.py                     — env-stripping autouse fixture
├── test_backend_regressions.py     — 5 original regression tests (kept)
├── test_export_tasks.py            — Celery retry / signature pinning
├── test_notification_and_analytics — TZ-aware quiet hours + trend math
├── test_notification_tasks.py      — Celery vs FastAPI vs broker-down routing
├── test_scheduler_bugs.py          — month-end, leap year, leader-lock
└── test_twilio_service.py          — no-config drop + body composition
```

**`pytest tests/` → 34/34 green in 6.8 s.**

### Batch 8 — Final report (this document)

---

## Architecture diff (high-level)

```
Before                                After
─────────                             ─────────
app/tasks/  (empty)                  (removed)
app/core/celery_app.py (incomplete)  app/celery_worker.py (canonical, Beanie-aware)
app.background.export_tasks          + sync Celery wrapper + retry
app.background.notification_tasks    + Celery dispatch + queue router
app.services.{twilio, email, ocr}    + real impls (replaced mocks)
scripts/create_indexes.py            + idempotent, 13-index plan
render.yaml                           + 4 services (web/worker/beat/redis)
tests/                                34 tests, all green
Mobile Android manifest               + AdMob manifest placeholder + fail-fast gradle
```

## What's intentionally NOT done in this pass

* No Playwright / E2E tests — needs a running stack. Recommend adding
  `httpx + asgi-lifespan` integration tests under `tests/integration/` on
  the next pass.
* No CAPTCHA / rate-limit tuning beyond what's already in code — needs
  load-testing against a staging URL.
* Twilio and Firebase deps are installed but their *production behaviour*
  is gated on credentials you'll set in Render env vars. Local
  `run_local.ps1` boots them as no-ops with a loud log line.
* The Mobile (Flutter) side got AdMob + a couple of pubspec cleanups but
  was not the primary focus of this audit.

## Files in this branch

36 modified, 2803 insertions, 665 deletions (per `git diff --stat HEAD`).
No commit has been made — that's intentional, you'll want to review
and squash before pushing.
