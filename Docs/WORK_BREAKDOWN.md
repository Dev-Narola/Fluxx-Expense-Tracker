# Flux — Complete Work Breakdown
### Personal Finance OS · Flutter + FastAPI · v1.0
**Created:** 21 March 2026 · **Stitch Project ID:** `6874149301272546025`

> **Status update — 20 Oct 2026.** ☑ done · ◐ built with known gaps. The gaps:
> - **11** No scheduled *local* notifications (daily summary, loan-due) — server push covers subscription/loan reminders.
> - **12** No SSL pinning (Render rotates certs; pin only once on a custom domain) and no root/jailbreak detection.
> - **13** Banner is on Home (contradicts the "never on Home" rule — deliberate `home_banner` unit); rewarded ad gates PDF export only, not "Excel older than 3 months" or "more than 3 budgets".
> - **18** UI polish not audited screen-by-screen.
> - **19** Backend has 56 tests incl. route-level ones; mobile has unit tests only (no widget/golden/integration tests).
> - **20** CI exists (`.github/workflows/ci.yml`); signing, Play listing and rollout are manual — see `Docs/LAUNCH_CHECKLIST.md`.

---

## STEP 1 — Project Scaffolding & Environment Setup

### Tasks
1. **Create Flutter project** with `flutter create` using package name `com.flux.finance`
2. **Set up folder structure** following GetX architecture:
   - `lib/app/` → bindings, routes, theme
   - `lib/core/` → constants, errors, interceptors, services, utils
   - `lib/data/` → models, sources (remote + local), repositories
   - `lib/domain/` → abstract repositories, use cases
   - `lib/presentation/` → controllers, screens, widgets
3. **Configure `pubspec.yaml`** — add all Flutter packages from `tech_stack.md`:
   - GetX, Retrofit + Dio, Hive + flutter_secure_storage
   - local_auth, google_sign_in, sign_in_with_apple
   - go_router, fl_chart, image_picker, firebase_messaging
   - google_mobile_ads, firebase_crashlytics, etc.
4. **Create FastAPI backend project** with:
   - `app/` folder structure (main, routers, models, schemas, services, utils)
   - `requirements.txt` with all Python packages from `tech_stack.md`
    - Local Python setup for FastAPI + Redis + Celery worker
5. **Set up environment variables (`.env`)** for both frontend and backend:
   - MongoDB Atlas URI, Redis URL, JWT secrets, Cloudinary keys
   - Twilio credentials, Firebase config, Google Cloud Vision API key
6. **Initialize Git** with `.gitignore`, branch strategy (`main`, `develop`, `feature/*`)
7. **Run `flutter pub get`** and **`build_runner build`** to verify setup compiles

| Status |
|:------:|
| ☑ |

---

## STEP 2 — Design System & Theme Implementation

### Tasks
1. **Define app color palette** from Stitch design system:
   - Dark mode primary: `#C6F135` (lime green), surface: `#131313`
   - Background hierarchy: `surface` → `surface_container_low` → `surface_container` → `surface_container_high`
   - Error: `#FFB4AB`, Secondary: `#2A7A00`
2. **Configure typography** using Google Fonts:
   - Headlines: Manrope (bold, display)
   - Body: Plus Jakarta Sans
   - Labels/Data: Space Grotesk / DM Mono for currency figures
3. **Build `AppTheme` class** with dark theme data:
   - `ThemeData`, `ColorScheme`, `TextTheme`, button styles, input decoration
   - Rounded corners: 8dp on cards, pill-shaped (100dp) on primary CTAs
4. **Implement design tokens** — spacing scale, elevation, shadow styles
5. **Create reusable widgets:**
   - `FluxCard` — no-border cards using surface color shifts
   - `FluxButton` — primary (lime), secondary (surface), outlined variants
   - `FluxTextField` — minimal inputs with focus transitions
   - `FluxBottomNavBar` — glassmorphic bottom navigation
   - `FluxAppBar` — custom app bar with back button + actions
   - `LedgerItem` — horizontal layout for transaction list items
   - `ShimmerLoader` — loading skeleton placeholder widget

| Status |
|:------:|
| ☑ |

---

## STEP 3 — Backend Core Setup (FastAPI + MongoDB + Redis)

### Tasks
1. **Configure FastAPI application** (`app/main.py`):
   - CORS middleware, HTTPS enforcement
   - Beanie ODM initialization with all 9 document models
   - Motor async MongoDB connection pool
   - Redis async connection (aioredis)
   - Error handling middleware
2. **Create all 9 Beanie document models** (from `MongoDB_Schema.md`):
   - `User`, `Wallet`, `WalletTransaction`, `Expense`, `ExpenseCategory`
   - `Subscription`, `IncomeEntry`, `Contact`, `LedgerEntry`
   - All embedded sub-models: `NotificationPreferences`, `Recurrence`, `ExpenseHistoryEntry`, `Settlement`, `SmsLog`
   - All enums: `AuthProvider`, `WalletTransactionType`, `WalletTransactionSource`, `PaymentMethod`, `RecurrenceCycle`, `SubscriptionStatus`, `SubscriptionCycle`, `IncomeSource`, `LedgerDirection`, `LedgerStatus`
3. **Create Pydantic request/response schemas** for each endpoint
4. **Set up MongoDB Atlas** — create cluster, configure indexes
5. **Apply MongoDB validation rules** (from `MongoDB_Schema.md` §15) in Compass
6. **Seed default expense categories** (Food 🍕, Transport 🚗, Shopping 🛒, Health 💊, Entertainment 🎬, Bills ⚡, Education 📚, Other 📦)
7. **Configure Redis** for OTP storage (TTL: 10 min), JWT blacklist, rate limiting

| Status |
|:------:|
| ☑ |

---

## STEP 4 — Authentication & Onboarding (Frontend + Backend)

### Stitch Screens
`01 Splash Landing` · `02 Onboarding 1–4` · `06 Register` · `07 Login Loading` · `08 OTP Verification` · `09 PIN Setup` · `10 Balance Setup`

### Backend Tasks
1. **Auth routers** — implement all 9 auth endpoints:
   - `POST /auth/register` — email + password registration with Pydantic validation
   - `POST /auth/verify-email` — OTP verification (Redis TTL)
   - `POST /auth/login` — JWT access (15 min) + refresh token (30 days)
   - `POST /auth/refresh` — rotate refresh token
   - `POST /auth/logout` — blacklist refresh token in Redis
   - `POST /auth/forgot-password` — trigger OTP email
   - `POST /auth/reset-password` — set new password (check last 3)
   - `POST /auth/google` — Google OAuth flow
   - `POST /auth/apple` — Apple Sign-in flow
2. **Password hashing** — bcrypt with salt rounds = 12
3. **JWT service** — access token (15 min), refresh token rotation
4. **OTP service** — generate, store in Redis (10 min TTL), single-use
5. **Rate limiting** — 10 req/min on auth, 5 req/min on OTP

### Frontend Tasks
6. **Splash Screen** — animated logo, check auth state, auto-navigate
7. **Onboarding screens (4 steps)** — swipeable cards with feature tour, skip option
8. **Register Screen** — email + password form, validation (8+ chars, 1 number, 1 special char)
9. **Login Screen** — email + password, Google Sign-In button, Apple Sign-In button
10. **OTP Verification Screen** — 6-digit code input with countdown timer (10 min)
11. **PIN Setup Screen** — 4/6 digit PIN entry with confirmation
12. **Biometric Setup Screen** — enable fingerprint/Face ID (optional, skip available)
13. **Initial Balance Setup Screen** — amount input with PIN re-entry to confirm
14. **Dio Interceptors** — JWT auto-attach, 401 → silent refresh, refresh failure → force logout
15. **`AuthController` (GetX)** — login state, token management, auto-refresh
16. **`AppLockController` (GetX)** — PIN validation, biometric prompt, inactivity timer (1 min), 5-attempt lockout with 30-second cooldown
17. **Store tokens in `flutter_secure_storage`** — never in SharedPreferences or Hive

| Status |
|:------:|
| ☑ |

---

## STEP 5 — Wallet & Balance Engine

### Stitch Screens
`11 Home (Dark)` · `12 Home (Light)` · `13 Wallet Detail`

### Backend Tasks
1. **Wallet endpoints:**
   - `GET /wallet` — compute & return current balance, income/expenses this month
   - `POST /wallet/initial-balance` — set once during onboarding
   - `PUT /wallet/adjust` — manual adjustment (PIN verified server-side), audit-logged
   - `GET /wallet/transactions` — paginated wallet transaction history
   - `GET /wallet/history` — 30-day daily balance snapshots
2. **Income endpoints:**
   - `POST /wallet/income` — add income entry, create wallet credit transaction
   - `PUT /wallet/income/{id}` — edit income, recalculate delta
   - `DELETE /wallet/income/{id}` — delete income, reverse wallet transaction
3. **Balance computation logic:**
   ```
   balance = initial_balance + SUM(credits) - SUM(debits)
   ```
   — computed from `wallet_transactions`, never stored as a running total

### Frontend Tasks
4. **Home Screen** — wallet balance card (count-up animation), income/spent this month, recent transactions
5. **Wallet Detail Screen** — full transaction history, 30-day balance line chart (`fl_chart`)
6. **Add Income Screen** — title, amount, source (salary/freelance/cash/other), date, note, recurring toggle
7. **Wallet Adjust Screen** — PIN re-entry required, creates `manual_adjustment` entry
8. **`WalletController` (GetX)** — `RxDouble` balance, fetch/add/edit income, adjustment
9. **Low Balance Alert** — local notification when balance drops below threshold (default ₹500)
10. **Hive caching** — store wallet data locally, serve from cache when offline

| Status |
|:------:|
| ☑ |

---

## STEP 6 — Expense Management

### Stitch Screens
`14 Add Expense` · `15 Bill Capture` · `16 OCR Result`

### Backend Tasks
1. **Expense endpoints:**
   - `GET /expenses` — list with filters (date range, category, payment method, search), pagination (20/page)
   - `POST /expenses` — create expense, auto-deduct wallet, create wallet debit transaction
   - `GET /expenses/{id}` — single expense with full detail
   - `PUT /expenses/{id}` — update expense, recalculate wallet delta (new - old amount), audit trail in `history` array
   - `DELETE /expenses/{id}` — soft delete (`is_deleted: true`), reverse wallet balance
   - `POST /expenses/{id}/bill` — upload bill image to Cloudinary, trigger OCR async
   - `DELETE /expenses/{id}/bill` — remove bill image
   - `GET /expenses/deleted` — list soft-deleted expenses (last 30 days)
   - `POST /expenses/{id}/restore` — restore soft-deleted expense
2. **Category endpoints:**
   - `GET /categories` — all categories (default + custom) for user
   - `POST /categories` — create custom category (name + color + icon)
   - `PUT /categories/{id}` — update category
   - `DELETE /categories/{id}` — delete, reassign expenses to "Other"
   - `PUT /categories/{id}/budget` — set monthly budget
3. **Bill OCR service** — Google Cloud Vision API, extract amount + merchant + date
4. **Recurring expense** — APScheduler job to auto-create on schedule

### Frontend Tasks
5. **Expense List Screen** — paginated (20/page, infinite scroll), grouped by date, filter/search bar
6. **Add Expense Screen** — form with title, amount, category picker, date, payment method, note, bill image, recurring toggle
7. **Edit Expense Screen** — all fields editable, amount change shows delta
8. **Expense Detail Screen** — full details, bill thumbnail (tap → full screen pinch-zoom)
9. **Bill Image Capture** — camera/gallery with `image_picker`, compress to ≤800KB
10. **OCR Auto-fill** — async suggestion toast: "Suggested: ₹X from [Merchant]" — tap to apply or dismiss
11. **Category Management screens** — list, add (name + color + icon picker), edit, delete with confirmation
12. **Category Detail Screen** — budget progress bar (₹X of ₹Y used)
13. **`ExpenseController` (GetX)** — CRUD, filter state, search, bill upload
14. **`CategoryController` (GetX)** — list, CRUD, budget management
15. **Hive caching** — offline expense cache with sync queue

| Status |
|:------:|
| ☑ |

---

## STEP 7 — Subscription Manager

### Stitch Screens
`22 Subscriptions Overview` · `24 Subscription Detail`

### Backend Tasks
1. **Subscription endpoints:**
   - `GET /subscriptions` — list all subscriptions for user
   - `POST /subscriptions` — create subscription
   - `GET /subscriptions/{id}` — single subscription detail
   - `PUT /subscriptions/{id}` — update subscription
   - `DELETE /subscriptions/{id}` — delete subscription
   - `PATCH /subscriptions/{id}/status` — change status (active/paused/cancelled)
   - `GET /subscriptions/upcoming` — due in next 7 days
   - `GET /subscriptions/summary` — total monthly burn, annual projection
2. **APScheduler daily job** (runs 09:00 AM):
   - Query active subscriptions where `(next_billing_date - today) ∈ reminder_days`
   - Send FCM push notification for each match
   - Trial ending alerts (separate check on `trial_end_date`)
   - Auto-deduct on billing date → create expense + wallet debit → advance `next_billing_date`
3. **FCM notification** service for subscription reminders

### Frontend Tasks
4. **Subscription List Screen** — sorted by next billing date, "Due This Week" section, monthly total, annual projection
5. **Add Subscription Screen** — name, amount, billing cycle, start date, category, trial toggle, auto-deduct toggle, custom reminder days
6. **Subscription Detail Screen** — full info, status change (pause/cancel), billing history
7. **Home Dashboard Card** — total monthly subscription burn (₹X/month)
8. **`SubscriptionController` (GetX)** — list, CRUD, status changes, monthly burn calculation

| Status |
|:------:|
| ☑ |

---

## STEP 8 — Borrow & Lend Tracker

### Stitch Screens
`25 Borrow & Lend Home` · `26 Contact Ledger` · `27 Add Entry`

### Backend Tasks
1. **Contact endpoints:**
   - `GET /contacts` — list contacts with net balances
   - `POST /contacts` — add contact (name + phone, valid Indian mobile 10-digit)
   - `PUT /contacts/{id}` — update contact
   - `DELETE /contacts/{id}` — delete, archive ledger entries
2. **Ledger endpoints:**
   - `GET /ledger` — all borrow/lend entries (paginated)
   - `POST /ledger` — add borrow or lend entry, update wallet (lend = deduct), send SMS
   - `PUT /ledger/{id}` — edit entry
   - `POST /ledger/{id}/settle` — record partial/full settlement, update wallet + contact net_balance
   - `POST /ledger/{id}/sms` — manually send SMS for an entry
   - `GET /contacts/{id}/ledger` — full ledger for one contact
   - `GET /ledger/summary` — net balance across all contacts
3. **Twilio SMS service:**
   - Auto-send on lend: "Hi {Contact}, {Your Name} has recorded lending ₹{Amount} to you..."
   - Auto-send on borrow: "Hi {Contact}, {Your Name} has recorded borrowing ₹{Amount} from you..."
   - Auto-send on settlement: "...repayment of ₹{Amount}. Remaining: ₹{Balance}..."
   - SMS log stored: status (sent/failed/pending), timestamp, Twilio SID, message preview

### Frontend Tasks
4. **Borrow & Lend Home Screen** — contact list with net balances, net summary card, search
5. **Contact Detail (Ledger) Screen** — per-contact transaction history, total given/received, settle button
6. **Add Contact Screen** — name + phone input, optional photo
7. **Add Ledger Entry Screen** — contact picker, amount, date, reason, due date (optional), direction toggle (borrow/lend)
8. **Settlement Screen** — record partial/full payment, remaining balance updates
9. **SMS Log Screen** — view all SMS events per entry (sent/failed/pending)
10. **SMS controls** — per-contact auto-send toggle, manual "Send SMS" button, customizable template in Settings
11. **`BorrowLendController` (GetX)** — contacts, ledger CRUD, settlements, SMS

| Status |
|:------:|
| ☑ |

---

## STEP 9 — Analytics Dashboard

### Stitch Screens
`28 Analytics Overview` · `29 Analytics Categories` · `30 Analytics Trends` · `36 Budget Detail`

### Backend Tasks
1. **Analytics endpoints:**
   - `GET /analytics/overview` — totals for date range (spent, income, net)
   - `GET /analytics/by-category` — spend grouped by category
   - `GET /analytics/trends` — monthly comparison for last 6 months
   - `GET /analytics/daily` — day-by-day spend for date range
   - `GET /analytics/budget-status` — budget vs actual per category

### Frontend Tasks
2. **Analytics Screen** with 4 tabs (using `fl_chart`):
   - **Overview tab** — date range selector, total spent/income/net, spending by payment method (bar chart), daily spending bar chart
   - **Categories tab** — donut chart by category, category list with % of total, tap → drill-down
   - **Trends tab** — 6-month bar chart comparison, average daily spend, highest spend day, month-over-month change
   - **Subscriptions tab** — monthly cost timeline, sorted by cost, upcoming renewals calendar
3. **Budget Detail Screen** — per-category progress bar (₹X of ₹Y), alert at 80% and 100%
4. **Home Dashboard components:**
   - Spent vs budget progress bar
   - Borrow/lend summary card (net: you're owed ₹X / you owe ₹X)
   - Top 3 spending categories (mini donut chart)
   - Recent transactions (last 5)
5. **`AnalyticsController` (GetX)** — chart data, date range state, filter

| Status |
|:------:|
| ☑ |

---

## STEP 10 — Export & Reports

### Backend Tasks
1. **Export endpoints:**
   - `POST /export/excel` — generate `.xlsx` with 4 sheets:
     - Sheet 1: All transactions (date, title, category, amount, payment method, note)
     - Sheet 2: Category summary (category, total, %)
     - Sheet 3: Income entries
     - Sheet 4: Borrow/lend ledger
   - `POST /export/pdf` — generate PDF with visual layout (balance summary, top categories, chart, table)
2. **Server-side Excel generation** using `openpyxl`
3. **Server-side PDF generation** using `reportlab`

### Frontend Tasks
4. **Export Screen** — date range picker, category filter, Excel/PDF option
5. **Excel Export** — download to device, auto-open share sheet
6. **PDF Report** — rewarded ad unlock (watch ad to download)
7. **Export restrictions** — last 3 months free, older data → rewarded ad unlock
8. **File handling** — `path_provider` for Downloads, `share_plus` for sharing, `open_filex` to open

| Status |
|:------:|
| ☑ |

---

## STEP 11 — Notifications & Reminders

### Backend Tasks
1. **FCM push notification service** using `firebase-admin`:
   - Subscription reminder (7/3/1 days before billing)
   - Trial ending alert
   - Each notification includes deep link payload
2. **Notification endpoints:**
   - `GET /notifications/preferences` — get user settings
   - `PUT /notifications/preferences` — update settings
   - `POST /notifications/device-token` — register FCM token
   - `DELETE /notifications/device-token` — remove token on logout

### Frontend Tasks
3. **Local notification setup** using `flutter_local_notifications`:
   - Subscription billed (on auto-deduct)
   - Budget 80% / 100% alerts
   - Low balance alert (debounced — max 1/day)
   - Recurring expense due (day before)
   - Loan due date reminder
   - SMS sent confirmation
   - Daily summary (optional, 9 PM): "You spent ₹X today"
4. **FCM integration** — `firebase_messaging` for remote push notifications
5. **Notification deep links** — each notification navigates to relevant screen
6. **Notification Preferences Screen** — toggle each type, quiet hours (e.g., 11 PM – 8 AM)
7. **`NotificationController` (GetX)** — FCM token, preferences, local notification scheduling

| Status |
|:------:|
| ◐ |

---

## STEP 12 — Security Layer

### Frontend Tasks
1. **SSL Certificate Pinning** — `ssl_pinning_plugin`, only accept known server certs
2. **Root/Jailbreak Detection** — `flutter_jailbreak_detection`, show warning + disable sensitive features
3. **Encrypted Local Storage** — all Hive boxes encrypted with AES-256 key from `flutter_secure_storage` (backed by Android Keystore)
4. **Screenshot Prevention** — `FLAG_SECURE` on balance, PIN, and transaction screens
5. **Clipboard Protection** — amount/balance fields don't expose to clipboard
6. **Auto Lock** — lock after inactivity, background → foreground always prompts biometric/PIN

### Backend Tasks
7. **JWT rotation** — refresh tokens rotated on each use
8. **Rate limiting** — via `slowapi`: 100 req/min general, 10 auth, 5 OTP
9. **Input validation** — all inputs via Pydantic v2, no raw MongoDB queries
10. **CORS whitelist** — app's bundle ID origin only
11. **Audit logging** — all wallet adjustments, PIN changes, account settings logged with timestamp + IP
12. **HTTPS only** — TLS 1.2+, HTTP → HTTPS redirect

### Data Privacy
13. **Full data export** — GDPR-style from Settings
14. **Account deletion** — hard-delete all data within 30 days
15. **Firebase Analytics** — non-PII events only (screen views, feature taps — no amounts/names)

| Status |
|:------:|
| ◐ |

---

## STEP 13 — Monetization (Google AdMob)

### Frontend Tasks
1. **Banner Ads (320×50)** — placed on:
   - Analytics screen (bottom)
   - Reports / Export screen (bottom)
   - Expense History list (bottom)
2. **Rewarded Ads** (full-screen, user-initiated):
   - Export PDF → "Watch a short ad to download"
   - Export Excel older than 3 months → "Watch ad to unlock"
   - More than 3 category budgets → "Watch ad to unlock more"
3. **Ad rules enforcement:**
   - ❌ Never on: Home, Expense entry/edit, PIN, Biometric, Borrow/Lend entry, any loading state
   - 60-second minimum refresh interval
   - Graceful failure: if ad fails to load, feature unlocks anyway
4. **`google_mobile_ads` integration** — banner + rewarded ad lifecycle management

| Status |
|:------:|
| ◐ |

---

## STEP 14 — Offline Sync & Connectivity

### Frontend Tasks
1. **Hive local database setup:**
   - Expense cache, wallet snapshot, subscription list, borrow/lend data
   - Encrypted Hive boxes for all financial data
2. **Offline write queue** (`pending_sync` Hive box):
   - Every write saves to Hive first, then fires API call
   - If API fails → entry queued with operation type + payload
3. **`ConnectivityService`** — listen for network state changes (`connectivity_plus`)
4. **`SyncService`** — on reconnect, process `pending_sync` queue in order, retry each
5. **Conflict resolution** — server wins for reads, last-write-wins (timestamp) for writes
6. **Offline behavior compliance** (from PRD §8.4):
   - View dashboard, expenses, subscriptions, borrow/lend → from Hive cache ✓
   - Add expense/subscription → saved to Hive, queued ✓
   - Export Excel → not available offline ✓
   - Send SMS → queued, sent on reconnect ✓

| Status |
|:------:|
| ☑ |

---

## STEP 15 — Settings & Profile

### Stitch Screens
`34 Settings` · `35 Change PIN`

### Frontend Tasks
1. **Settings Screen** — full settings page with sections:
   - Profile (name, email, avatar)
   - Security (Change PIN, Biometric toggle, Auto-lock timeout)
   - Notifications (toggle each type, quiet hours)
   - Wallet (Low balance threshold adjustment)
   - Data (Export all data, Delete account)
   - About (App version, Privacy Policy, Terms)
2. **Profile Screen** — edit name, avatar upload
3. **Change Password Screen** — current + new password flow
4. **Change PIN Screen** — current PIN → new PIN → confirm
5. **Biometric Settings Screen** — enable/disable
6. **Notification Preferences Screen** — individual toggles for all 9 notification types, quiet hours picker
7. **Security Settings Screen** — auto-lock timeout, screenshot prevention toggle
8. **Data Export Request Screen** — trigger full GDPR-style export
9. **Delete Account Screen** — confirmation flow, 30-day deletion countdown
10. **`SettingsController` (GetX)** — profile, preferences, security settings management

| Status |
|:------:|
| ☑ |

---

## STEP 16 — Background Jobs & Celery Workers

### Backend Tasks
1. **Celery worker setup** — Redis as message broker
2. **APScheduler daily jobs** (09:00 AM):
   - Subscription reminder scan
   - Trial ending alert scan
   - Auto-deduct on billing date
   - Advance `next_billing_date` after deduct
3. **Recurring expense job** — auto-create expense entries on schedule
4. **SMS dispatch job** — async Twilio SMS sending via Celery task
5. **OCR job** — async Google Cloud Vision processing of bill images
6. **Soft-delete cleanup** — TTL index on `expenses.deleted_at` (30 days)
7. **Daily balance snapshot** — store midnight balance for 30-day chart
8. **Flower dashboard** — Celery monitoring at `/flower`

| Status |
|:------:|
| ☑ |

---

## STEP 17 — Firebase Integration

### Tasks
1. **Firebase project setup** — create project, download `google-services.json` + `GoogleService-Info.plist`
2. **Firebase Crashlytics** — crash reporting for Flutter app
3. **Firebase Analytics** — screen views + feature taps (non-PII only)
4. **Firebase Remote Config** — feature flags without app update
5. **Firebase Cloud Messaging (FCM)** — token registration, remote push notifications
6. **`firebase-admin` (backend)** — server-side FCM notification dispatch

| Status |
|:------:|
| ☑ |

---

## STEP 18 — UI Polish & Edge States

### Tasks
1. **Loading states** — shimmer skeletons (`shimmer` package) for all list/detail screens
2. **Empty states** — custom illustrations for:
   - No expenses yet, No subscriptions, No contacts, No income
3. **Error states** — friendly error messages with retry buttons
4. **Pull-to-refresh** on all list screens
5. **Animations:**
   - Balance count-up animation on Home screen
   - Page transitions (slide, fade)
   - Micro-animations on buttons, toggles, progress bars
6. **Responsive layout** — support 4.5" to 7" screens (portrait only)
7. **Currency formatting** — Indian number system (₹1,00,000)
8. **Date formatting** — DD MMM YYYY (e.g., 21 Mar 2026)
9. **Confirmation dialogs** — bottom sheet confirmations for delete actions
10. **Snackbar/toast notifications** — success, error, info feedback

| Status |
|:------:|
| ◐ |

---

## STEP 19 — Testing & QA

### Backend Testing
1. **Unit tests** — all services, utils, validators (pytest)
2. **Integration tests** — all API endpoints with async test client (httpx)
3. **Test data** — faker-generated test users, expenses, subscriptions

### Frontend Testing
4. **Widget tests** — all reusable components
5. **Controller tests** — all GetX controllers
6. **Integration tests** — critical user flows (register → login → add expense)
7. **Golden tests** — screenshot comparison for key screens

### Manual QA
8. **Full regression testing** — all features end-to-end on physical device
9. **Offline mode testing** — verify all offline behaviors from PRD §8.4
10. **Security testing** — SSL pinning, root detection, PIN lockout, token rotation

| Status |
|:------:|
| ◐ |

---

## STEP 20 — CI/CD & Play Store Launch

### Tasks
1. **GitHub Actions CI pipeline:**
   - On PR to `develop`: lint → unit tests → build APK
   - On merge to `main`: build release APK → deploy backend
2. **Backend deployment** — Railway/Render (Python app)
3. **Play Store listing preparation:**
   - App icon, feature graphic, screenshots (5+ screens)
   - App description, short description, keywords
   - Privacy policy, terms of service
   - Content rating questionnaire
   - Data safety section
4. **Signing** — generate upload key, configure app signing
5. **Staged rollout** — 10% → 50% → 100%
6. **Post-launch monitoring:**
   - Crash-free sessions > 99%
   - Play Store rating target ≥ 4.2
   - AdMob revenue tracking

| Status |
|:------:|
| ◐ |

---

> **Total estimated timeline:** ~16 weeks (as per PRD Release Roadmap)
> - Weeks 1–3: Steps 1–3 (Foundation)
> - Weeks 4–7: Steps 4–6 (Core Features)
> - Weeks 8–10: Steps 7–8 (Subscriptions + Borrow/Lend)
> - Weeks 11–12: Steps 9–10 (Analytics + Export)
> - Weeks 13–14: Steps 11–18 (Security, Ads, Polish)
> - Weeks 15–16: Steps 19–20 (Testing + Launch)
