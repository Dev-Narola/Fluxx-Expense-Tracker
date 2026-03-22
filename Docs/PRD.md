# Product Requirements Document (PRD)
## Expense Tracker — Personal Finance OS
**Version:** 1.0
**Platform:** Android (Play Store) · iOS (App Store — future)
**Last Updated:** March 2026
**Status:** Pre-development

---

## Table of Contents

1. [Product Overview](#1-product-overview)
2. [Goals and Success Metrics](#2-goals-and-success-metrics)
3. [User Personas](#3-user-personas)
4. [Feature Modules](#4-feature-modules)
   - 4.1 Authentication & Onboarding
   - 4.2 Wallet & Balance Engine
   - 4.3 Expense Management
   - 4.4 Subscription Manager
   - 4.5 Borrow / Lend Tracker
   - 4.6 Analytics Dashboard
   - 4.7 Export & Reports
   - 4.8 Notifications & Reminders
   - 4.9 Security Layer
   - 4.10 Monetization (v1)
5. [User Stories](#5-user-stories)
6. [API Contracts](#6-api-contracts)
7. [Data Models](#7-data-models)
8. [Non-Functional Requirements](#8-non-functional-requirements)
9. [Screen Inventory](#9-screen-inventory)
10. [GetX Architecture](#10-getx-architecture)
11. [Release Roadmap](#11-release-roadmap)
12. [Risk Register](#12-risk-register)

---

## 1. Product Overview

### 1.1 Problem Statement

Most people in India manage money across multiple informal channels — cash expenses, UPI transactions, informal lending to friends and family, and recurring subscriptions across different apps. No single tool ties all of this together in a simple, offline-capable, secure mobile app designed for the Indian user's daily financial reality.

### 1.2 Solution

A personal finance OS that tracks every rupee: what you spent, what you owe, who owes you, what subscriptions are draining your account, and what your real-time balance is — all in one place, with a clean dashboard, SMS-based accountability for loans, and full offline support.

### 1.3 Product Principles

- **Offline-first.** Every core action works without internet. Syncs when reconnected.
- **Trust through transparency.** Balance is always computed, never manually overridden without PIN.
- **Low friction.** Adding an expense takes under 10 seconds. Bill capture is one tap.
- **Non-intrusive monetization.** Ads only where they do not disrupt financial flow.
- **Privacy by design.** All sensitive data encrypted at rest and in transit.

### 1.4 Scope — Version 1.0

- Android only (Play Store)
- Single-user (no shared/family wallet in v1)
- INR primary currency (multi-currency in v2)
- Google Ads monetization (subscription Pro plan in v2)
- English UI (regional language support in v2)

---

## 2. Goals and Success Metrics

### 2.1 Business Goals

| Goal | Metric | Target (Month 3) |
|---|---|---|
| Acquire users | Play Store installs | 5,000+ |
| Retain users | Day-30 retention | > 35% |
| Monetize | AdMob revenue | > ₹15,000/month |
| Quality | Play Store rating | ≥ 4.2 stars |
| Stability | Crash-free sessions | > 99% |

### 2.2 User Goals

| Goal | How we measure |
|---|---|
| User knows their exact balance at all times | Home screen balance accuracy vs manual check |
| User never misses a subscription renewal | Reminder notification open rate > 60% |
| User tracks borrow/lend without awkwardness | SMS sent per borrow entry > 70% |
| User understands monthly spending patterns | Dashboard session duration > 2 min |

---

## 3. User Personas

### Persona 1 — Raj, 24, Working Professional
- Earns ₹35,000/month salary
- Has Netflix, Spotify, Hotstar, gym membership subscriptions
- Frequently lends small amounts to friends (₹200–₹2,000)
- Uses UPI daily but loses track of cash expenses
- Pain: Doesn't know how much he has left 10 days before payday
- Goal: See live balance, get warned before subscriptions renew

### Persona 2 — Priya, 31, Freelancer
- Income is irregular — 2–4 payments per month
- Needs to track business vs personal expenses for taxes
- Takes and gives money with 3–4 regular contacts
- Pain: Manually maintains a notes app for who owes what
- Goal: One place for all money flow, exportable for CA

### Persona 3 — Suresh, 45, Small Business Owner
- Manages personal and household expenses
- Wife also spends from a shared cash pool (no digital track)
- Pays several annual subscriptions and often forgets renewals
- Pain: Surprised by large annual charges (domain, software, insurance)
- Goal: Annual subscription calendar, budget alerts

---

## 4. Feature Modules

---

### 4.1 Authentication and Onboarding

#### 4.1.1 Registration
- User registers with email + password
- Email OTP verification required before account activation
- Password: minimum 8 characters, at least 1 number and 1 special character
- On successful registration → guided onboarding flow (3 steps)

#### 4.1.2 Social Login
- Google Sign-In (mandatory for Android)
- Apple Sign-In (required for iOS App Store — implement in v1 even if iOS launch is v2)
- On first social login → check if email already exists → merge or create
- Social login users skip password but still set PIN on first launch

#### 4.1.3 Login Flow
- Email + password login
- JWT access token (15-minute expiry) + refresh token (30-day expiry)
- Refresh token stored in `flutter_secure_storage`
- On 401 → auto-refresh silently via Dio interceptor
- On refresh failure → force logout, show login screen

#### 4.1.4 Onboarding (First Launch Only)
- Step 1: Set 4-digit or 6-digit PIN (mandatory)
- Step 2: Enable biometric (optional, can skip)
- Step 3: Set initial wallet balance (required, PIN re-entry to confirm)
- Step 4: Quick feature tour — 4 swipeable cards (skip available)

#### 4.1.5 App Lock
- PIN or biometric prompt on every cold start
- Auto-lock after configurable inactivity timeout (default: 1 minute)
- Wrong PIN: 5 attempts allowed → 30-second cooldown → repeat 3 times → account lockout, email reset required
- Biometric fallback to PIN always available
- Screenshot prevention enabled on PIN / sensitive screens

#### 4.1.6 Forgot Password
- Email OTP reset flow
- OTP valid for 10 minutes, single use
- New password must differ from last 3 passwords

---

### 4.2 Wallet and Balance Engine

#### 4.2.1 Initial Balance Setup
- Set once during onboarding
- Requires PIN re-entry to confirm (prevents accidental entry)
- Stored encrypted in MongoDB (server) and Hive (local)
- Can be edited later from Settings → Wallet → Adjust Balance (PIN required, audit-logged)
- Adjustment creates a `manual_adjustment` wallet transaction entry

#### 4.2.2 Balance Computation
Balance is always computed — never a stored running total:

```
current_balance =
  initial_balance
  + SUM(income_entries)
  + SUM(loan_repayments_received)
  - SUM(expenses)
  - SUM(subscription_auto_debits)
  - SUM(money_lent_to_contacts)
  + SUM(manual_positive_adjustments)
  - SUM(manual_negative_adjustments)
```

This ensures editing or deleting any past transaction automatically corrects the balance.

#### 4.2.3 Income Entry
- User can add income: title, amount, source (salary / freelance / cash / other), date, note
- Income is not an expense — it appears in wallet transactions with `type: credit`
- Salary income can be set as recurring (monthly on a specific date)

#### 4.2.4 Wallet Home Card
- Displayed prominently at top of home screen
- Shows: current balance (large), income this month (small), spent this month (small)
- Tap → opens Wallet Detail screen (full transaction history)
- Balance goes red if below user-set low-balance threshold (default ₹500)
- Balance animates (count-up) on first load

#### 4.2.5 Balance History Graph
- Daily balance snapshots stored in Hive at midnight
- 30-day line chart on Wallet Detail screen
- Shows balance trajectory — user can see the impact of large expenses visually

#### 4.2.6 Low Balance Alert
- Local notification fires when balance drops below threshold after any deduction
- Threshold configurable in Settings (default ₹500)
- Max one alert per day (debounced — not one per expense)

---

### 4.3 Expense Management

#### 4.3.1 Add Expense
Fields:
- Title (required)
- Amount (required, numeric, supports decimals)
- Category (required — select from user's list)
- Date (required, defaults to today, can be past)
- Payment method (cash / UPI / card / net banking / other)
- Note (optional, 200 char limit)
- Bill image (optional — camera or gallery)
- Recurring (toggle — daily / weekly / monthly / yearly)

On save:
- Deducts from wallet balance immediately
- If bill image attached → uploaded to Cloudinary → OCR triggered asynchronously
- OCR result shown as "Suggested: ₹X from [Merchant]" toast — user can apply or ignore

#### 4.3.2 Edit Expense
- All fields editable except `created_at`
- Amount change → recalculates wallet balance delta (new_amount - old_amount)
- Bill image can be replaced or removed
- Edit creates an audit trail in `expense_history` sub-document

#### 4.3.3 Delete Expense
- Soft delete (marked `is_deleted: true`, excluded from queries)
- Confirms via bottom sheet dialog before deleting
- Balance reverses (adds back deleted amount)
- Deleted expenses appear in a "Recently deleted" section for 30 days, then hard-deleted

#### 4.3.4 Expense List
- Paginated list (20 items per page, infinite scroll)
- Grouped by date (Today, Yesterday, [date])
- Filter: date range, category, payment method, amount range
- Search: full-text search on title and note
- Sort: date (default), amount, category

#### 4.3.5 Bill Image Capture
- Camera: opens in-app camera using `image_picker`
- Gallery: select from device
- Image compressed to max 800KB before upload
- Displayed as thumbnail on expense card
- Tap → full-screen view with pinch-zoom

#### 4.3.6 OCR Auto-fill
- Google Cloud Vision API processes uploaded bill image
- Extracts: total amount, merchant name, date
- Returns as suggestion — user taps to apply, or ignores
- OCR is async — does not block expense save
- OCR fails gracefully (no error shown, fields just stay empty)

#### 4.3.7 Category Management
- Default categories: Food, Transport, Shopping, Health, Entertainment, Bills, Education, Other
- User can create custom categories: name + color + icon (from preset icon set)
- User can edit or delete custom categories
- Deleting a category reassigns its expenses to "Other"
- Each category can have a monthly budget set (optional)
- Budget progress bar shown on category detail screen

#### 4.3.8 Recurring Expenses
- User marks expense as recurring with a cycle
- APScheduler job auto-creates expense entry on each due date
- User notified before each recurring entry: "Netflix ₹649 is due tomorrow — auto-added"
- User can pause or cancel a recurring expense

---

### 4.4 Subscription Manager

#### 4.4.1 Add Subscription
Fields:
- Name (required, e.g. "Netflix", "Gym")
- Amount (required)
- Billing cycle: monthly / yearly / weekly / custom (N days)
- Start date (required)
- Next billing date (auto-calculated, editable)
- Category tag (e.g. Entertainment, Health)
- Is trial (toggle) — if yes, trial end date (required)
- Auto-deduct from wallet (toggle, default on)
- Custom reminder days (default [7, 3, 1])
- Notes (optional)
- Logo / icon (auto-fetched by name if available, else default)

#### 4.4.2 Subscription States
- **Active** — billing normally
- **Trial** — in free trial, converts to paid on trial end date
- **Paused** — user paused (no auto-deduct, reminders suppressed)
- **Cancelled** — no billing, kept for history

#### 4.4.3 Reminder Engine (APScheduler)
- Runs every day at 09:00 AM server time
- Queries: all active subscriptions where `(next_billing_date - today) IN reminder_days`
- For each match: sends FCM push notification via Firebase
- Notification payload: subscription name, amount, days remaining, deep link to subscription detail
- Trial ending: separate check on `trial_end_date` — sends "Your [name] free trial ends in X days. You will be charged ₹Y."
- On billing date: if `auto_deduct = true` → creates expense entry automatically → advances `next_billing_date` → sends confirmation notification

#### 4.4.4 Subscription Dashboard Card
- Home screen shows: total monthly subscription burn (₹X/month)
- Tap → Subscription screen
- Subscription screen shows:
  - Active subscriptions list (sorted by next billing date)
  - Monthly total and yearly projection
  - "Due this week" section at top
  - Unused detection badge: "Not opened this month" (v2 — requires usage tracking)

#### 4.4.5 Subscription Insights
- Total monthly cost card
- Most expensive subscription highlight
- Annual cost projection
- Year-over-year comparison (v2)

---

### 4.5 Borrow and Lend Tracker

#### 4.5.1 Contacts
- User adds contacts: name (required), phone number (required), photo (optional)
- Contact phone used for SMS — must be valid Indian mobile number (10 digits, starts with 6–9)
- Contacts are app-internal (not synced from device contacts — privacy-first)
- Option to import from device contacts (with permission)

#### 4.5.2 Borrow Entry (Someone gave you money)
Fields:
- Contact (required — select from contact list)
- Amount (required)
- Date (required, default today)
- Reason / note (optional)
- Due date (optional)

On save:
- Creates ledger entry with `direction: borrowed`
- Does NOT affect wallet balance (borrowed money is liability, not income — unless user toggles "Add to wallet")
- SMS sent automatically to contact: "Hi [Contact], [Your Name] has recorded borrowing ₹[Amount] from you on [Date]. Reason: [Note]. — Sent via ExpenseApp"

#### 4.5.3 Lend Entry (You gave someone money)
Fields same as borrow, direction `lent`.

On save:
- Creates ledger entry with `direction: lent`
- Deducts from wallet balance (money left your pocket)
- SMS sent automatically to contact: "Hi [Contact], [Your Name] has recorded lending ₹[Amount] to you on [Date]. Reason: [Note]. — Sent via ExpenseApp"

#### 4.5.4 Partial Settlement
- User can record partial payment: "Rohan paid back ₹500 of ₹1,200"
- Remaining balance shown on contact card
- Settlement adds to wallet balance (money came back)
- SMS sent: "Hi [Contact], [Your Name] has recorded a repayment of ₹[Amount]. Remaining: ₹[Balance]. — Sent via ExpenseApp"

#### 4.5.5 Full Settlement
- Mark entry as fully settled
- Wallet balance updated
- Contact card shows ₹0 balance
- Entry archived (not deleted)

#### 4.5.6 SMS Controls
- Auto-send SMS toggle (per contact, default on)
- Manual "Send SMS" button on any ledger entry
- SMS template customizable in Settings
- SMS log stored: status (sent / failed / pending), timestamp, content preview
- SMS sent via Twilio API (server-side, not device SMS — works even with DND)

#### 4.5.7 Contact Ledger View
- Per-contact screen shows:
  - Net balance (positive = they owe you, negative = you owe them)
  - Full transaction history with this contact
  - Total given, total received
  - Settlement button

---

### 4.6 Analytics Dashboard

#### 4.6.1 Home Dashboard
Components:
- Wallet balance card (live)
- This month: spent vs budget progress bar
- Subscription burn card (monthly total)
- Borrow/lend summary (net: you're owed ₹X / you owe ₹X)
- Top 3 spending categories (mini donut chart)
- Recent transactions (last 5)

#### 4.6.2 Full Analytics Screen
Tabs: Overview · Categories · Trends · Subscriptions

**Overview tab:**
- Date range selector (this week / this month / last month / custom)
- Total spent, total income, net (income - expenses)
- Spending by payment method (bar chart)
- Daily spending bar chart

**Categories tab:**
- Donut chart — spend by category
- Category list with amount, % of total, bar fill
- Tap category → drill-down: list of expenses, budget vs actual

**Trends tab:**
- Monthly spend comparison: last 6 months (bar chart)
- Average daily spend
- Highest spend day of week
- Month-over-month change (% up/down per category)

**Subscriptions tab:**
- Monthly subscription cost timeline
- List sorted by cost
- Upcoming renewals calendar view

#### 4.6.3 Budget Tracking
- Set budget per category (monthly)
- Progress bar on home and category screen: ₹X of ₹Y used
- Alert when 80% of budget used (notification)
- Alert when 100% of budget exceeded

---

### 4.7 Export and Reports

#### 4.7.1 Excel Export
- User selects: date range (start date – end date)
- User selects: which categories to include (all by default)
- Export generates `.xlsx` with:
  - Sheet 1: All transactions (date, title, category, amount, payment method, note)
  - Sheet 2: Category summary (category, total amount, % of total)
  - Sheet 3: Income entries
  - Sheet 4: Borrow/lend ledger
- File saved to device Downloads folder
- Share sheet opened automatically

#### 4.7.2 PDF Report (Rewarded Ad unlock in v1)
- Monthly or custom range summary
- Visual layout: balance summary, top categories, spending chart image, transaction table
- Shareable as PDF

#### 4.7.3 Export Restrictions (v1 free tier)
- Last 3 months: free
- Older data export: watch rewarded ad to unlock (one ad per export session)

---

### 4.8 Notifications and Reminders

#### 4.8.1 Notification Types

| Type | Trigger | Channel |
|---|---|---|
| Subscription reminder | 7 / 3 / 1 days before billing | FCM push |
| Trial ending | N days before trial_end_date | FCM push |
| Subscription billed | On auto-deduct | Local |
| Budget 80% alert | Cumulative spend crosses 80% of budget | Local |
| Budget exceeded | Cumulative spend crosses 100% of budget | Local |
| Low balance alert | Balance drops below threshold | Local |
| Recurring expense due | Day before recurring expense | Local |
| Loan due date | If due date set on borrow entry | Local |
| SMS sent confirmation | After Twilio SMS fires | Local |

#### 4.8.2 Notification Preferences
- User can toggle each notification type on/off in Settings
- Quiet hours: user sets time range where no notifications fire (e.g. 11 PM – 8 AM)
- Daily summary notification (optional): "You spent ₹X today" — sent at 9 PM

#### 4.8.3 Notification Deep Links
- Every notification deep-links to the relevant screen
- Subscription notification → opens that subscription's detail
- Budget alert → opens that category's drill-down
- Balance alert → opens Wallet screen

---

### 4.9 Security Layer

#### 4.9.1 Flutter App Security
- **SSL Certificate Pinning:** App only accepts connections to known server certificates. Prevents MITM attacks.
- **Root / Jailbreak Detection:** App detects rooted Android or jailbroken iOS. Shows warning; sensitive features (wallet balance, PIN screen) disabled on rooted devices.
- **Encrypted Local Storage:** All Hive boxes encrypted with AES-256 key stored in `flutter_secure_storage` (backed by Android Keystore / iOS Keychain).
- **Token Storage:** JWT access token and refresh token stored only in `flutter_secure_storage` — never in SharedPreferences or plain Hive.
- **Screenshot Prevention:** `FLAG_SECURE` set on all screens containing balance, PIN, or transaction data.
- **Auto Lock:** App locks after inactivity timeout. Background → foreground always prompts biometric/PIN.
- **Clipboard Protection:** Amount and balance fields do not expose content to clipboard on sensitive screens.

#### 4.9.2 Backend Security
- **JWT:** Short-lived access tokens (15 min). Refresh tokens rotated on each use.
- **Password Hashing:** bcrypt with salt rounds = 12.
- **Rate Limiting:** Nginx rate limits: 100 req/min general, 10 req/min on auth endpoints, 5 req/min on OTP endpoints.
- **Input Validation:** All inputs validated via Pydantic v2. No raw MongoDB queries — all through Beanie ODM.
- **CORS:** Whitelist only. App's bundle ID origin allowed.
- **Audit Log:** All wallet adjustments, PIN changes, and account setting changes are logged with timestamp and IP.
- **OTP Expiry:** OTP TTL = 10 minutes, stored in Redis with auto-expiry. Single-use enforced.
- **HTTPS Only:** All endpoints served over TLS 1.2+. HTTP redirected to HTTPS.

#### 4.9.3 Data Privacy
- User can request full data export (GDPR-style) from Settings
- User can delete account — all data hard-deleted within 30 days
- No third-party analytics SDKs receive financial data
- Firebase Analytics events are non-PII (screen views, feature taps — no amounts or names)

---

### 4.10 Monetization — Version 1

#### 4.10.1 Google AdMob Integration
**Banner Ads (320×50):**
- Analytics screen — bottom of screen
- Reports / Export screen — bottom of screen
- Expense History list screen — bottom of screen

**Rewarded Ads (full-screen, user-initiated):**
- Export PDF report → "Watch a short ad to download"
- Export Excel data older than 3 months → "Watch a short ad to unlock"
- Set more than 3 expense category budgets → "Watch a short ad to unlock more"

**Interstitial Ads — NOT used in v1** (hurts UX and rating for a finance app)

**Ad rules:**
- Never shown on: Home dashboard, Expense entry/edit, PIN screen, Biometric screen, Borrow/lend entry, any loading state
- Ad refresh interval: 60 seconds minimum
- Graceful failure: if ad fails to load, feature unlocks anyway (no frustrating hard block)

#### 4.10.2 Version 2 Business Model (Planned)
- **Pro subscription:** ₹99/month or ₹699/year
- Pro features: AI spending insights, unlimited budgets, multi-currency, family wallet, WhatsApp notifications, extended export history, no ads
- Free tier: all v1 features with ads

---

## 5. User Stories

### Authentication
- As a new user, I can register with email and password so that I have a secure personal account.
- As a user, I can log in with Google so that I don't have to remember a password.
- As a user, I can set a PIN so that my financial data is protected even if someone unlocks my phone.
- As a user, I can use fingerprint to open the app so that I don't have to type my PIN every time.
- As a user, I am automatically logged out after inactivity so that my data stays safe if I leave my phone unattended.

### Wallet
- As a user, I can set my initial balance so that the app knows how much money I currently have.
- As a user, I can see my current balance on the home screen so that I always know exactly how much I have.
- As a user, I can add income entries so that my balance increases when I receive money.
- As a user, I receive an alert when my balance drops below my threshold so that I know when funds are running low.
- As a user, I can see a 30-day balance graph so that I can understand how my money flowed over the month.

### Expenses
- As a user, I can add an expense in under 10 seconds so that tracking doesn't interrupt my day.
- As a user, I can take a photo of a bill so that I have proof of the transaction.
- As a user, I can have the amount and merchant auto-filled from a bill photo so that I save time on data entry.
- As a user, I can create custom categories so that my expenses are organised the way I think.
- As a user, I can set a monthly budget per category so that I know when I am overspending.
- As a user, I can filter my expense history by date, category, or payment method so that I can find specific transactions quickly.

### Subscriptions
- As a user, I can add my subscriptions with billing cycles so that I have a complete picture of my recurring costs.
- As a user, I receive a notification 7 days before a subscription renews so that I can decide whether to cancel it in time.
- As a user, I receive a notification 1 day before a subscription renews so that I am not surprised by the charge.
- As a user, I can mark a subscription as a free trial so that I get a specific alert before it converts to paid.
- As a user, my wallet balance is automatically deducted on a subscription billing date so that I don't have to manually enter it.
- As a user, I can see the total monthly cost of all my subscriptions so that I know how much is committed before I even spend.

### Borrow and Lend
- As a user, I can add a contact and record money I lent them so that I never forget who owes me.
- As a user, an SMS is automatically sent to the contact when I record a transaction so that there is a shared record.
- As a user, I can record a partial repayment so that the remaining balance is always accurate.
- As a user, I can see the net balance per contact so that I know at a glance who owes me what.
- As a user, I can manually send an SMS reminder to a contact so that I can nudge them without an awkward conversation.

### Analytics
- As a user, I can see a breakdown of my spending by category so that I know where my money is going.
- As a user, I can compare my spending month over month so that I can see trends in my habits.
- As a user, I can export my expenses to Excel for any date range so that I can share data with my CA or analyse it in a spreadsheet.

---

## 6. API Contracts

### Base URL
```
Production:  https://api.expenseapp.in/v1
Staging:     https://staging-api.expenseapp.in/v1
```

### Authentication Headers
```
Authorization: Bearer <access_token>
Content-Type: application/json
```

### Auth Endpoints

```
POST   /auth/register            Register with email + password
POST   /auth/verify-email        Verify OTP sent to email
POST   /auth/login               Login, returns access + refresh tokens
POST   /auth/refresh             Exchange refresh token for new access token
POST   /auth/logout              Blacklist refresh token
POST   /auth/forgot-password     Trigger OTP for password reset
POST   /auth/reset-password      Set new password with OTP
POST   /auth/google              Google OAuth login
POST   /auth/apple               Apple Sign-in
```

### Wallet Endpoints

```
GET    /wallet                   Get wallet summary (balance, income, expenses this month)
POST   /wallet/initial-balance   Set initial balance (onboarding only)
PUT    /wallet/adjust            Manual balance adjustment (PIN verified server-side)
GET    /wallet/transactions      Paginated wallet transaction history
GET    /wallet/history           30-day daily balance snapshots
POST   /wallet/income            Add income entry
PUT    /wallet/income/{id}       Edit income entry
DELETE /wallet/income/{id}       Delete income entry
```

### Expense Endpoints

```
GET    /expenses                 List expenses (filter: from, to, category, payment_method, search)
POST   /expenses                 Create expense
GET    /expenses/{id}            Get single expense
PUT    /expenses/{id}            Update expense
DELETE /expenses/{id}            Soft delete expense
POST   /expenses/{id}/bill       Upload bill image
DELETE /expenses/{id}/bill       Remove bill image
GET    /expenses/deleted         List soft-deleted expenses (last 30 days)
POST   /expenses/{id}/restore    Restore soft-deleted expense
```

### Category Endpoints

```
GET    /categories               List all categories (default + custom)
POST   /categories               Create custom category
PUT    /categories/{id}          Update category
DELETE /categories/{id}          Delete category (reassigns expenses to Other)
PUT    /categories/{id}/budget   Set monthly budget for category
```

### Subscription Endpoints

```
GET    /subscriptions            List all subscriptions
POST   /subscriptions            Create subscription
GET    /subscriptions/{id}       Get single subscription
PUT    /subscriptions/{id}       Update subscription
DELETE /subscriptions/{id}       Delete subscription
PATCH  /subscriptions/{id}/status  Change status (active/paused/cancelled)
GET    /subscriptions/upcoming   Subscriptions due in next 7 days
GET    /subscriptions/summary    Monthly burn total, annual projection
```

### Borrow/Lend Endpoints

```
GET    /contacts                 List contacts
POST   /contacts                 Add contact
PUT    /contacts/{id}            Update contact
DELETE /contacts/{id}            Delete contact (archive ledger entries)
GET    /contacts/{id}/ledger     Full ledger for one contact
GET    /ledger                   All borrow/lend entries (paginated)
POST   /ledger                   Add borrow or lend entry
PUT    /ledger/{id}              Edit entry
POST   /ledger/{id}/settle       Record partial or full settlement
POST   /ledger/{id}/sms          Manually send SMS for an entry
GET    /ledger/summary           Net balance across all contacts
```

### Analytics Endpoints

```
GET    /analytics/overview       Totals for date range (spent, income, net)
GET    /analytics/by-category    Spend grouped by category
GET    /analytics/trends         Monthly comparison last 6 months
GET    /analytics/daily          Day-by-day spend for date range
GET    /analytics/budget-status  Budget vs actual per category
```

### Export Endpoints

```
POST   /export/excel             Generate Excel file, returns download URL
POST   /export/pdf               Generate PDF report, returns download URL
```

### Notification Endpoints

```
GET    /notifications/preferences     Get user notification settings
PUT    /notifications/preferences     Update notification settings
POST   /notifications/device-token    Register FCM device token
DELETE /notifications/device-token    Remove FCM device token on logout
```

---

## 7. Data Models

### User
```json
{
  "_id": "ObjectId",
  "email": "string (unique, indexed)",
  "password_hash": "string (bcrypt)",
  "name": "string",
  "phone": "string (optional)",
  "avatar_url": "string (optional)",
  "auth_provider": "email | google | apple",
  "is_email_verified": "boolean",
  "pin_hash": "string (bcrypt)",
  "biometric_enabled": "boolean",
  "low_balance_threshold": "number (default 500)",
  "notification_preferences": {
    "subscription_reminders": true,
    "budget_alerts": true,
    "low_balance": true,
    "daily_summary": false,
    "quiet_hours_start": "22:00",
    "quiet_hours_end": "08:00"
  },
  "fcm_tokens": ["string"],
  "created_at": "datetime",
  "updated_at": "datetime",
  "last_login": "datetime",
  "is_active": true
}
```

### Wallet
```json
{
  "_id": "ObjectId",
  "user_id": "ObjectId (indexed)",
  "initial_balance": "number",
  "initial_balance_set_at": "datetime",
  "currency": "INR",
  "created_at": "datetime",
  "updated_at": "datetime"
}
```

### WalletTransaction
```json
{
  "_id": "ObjectId",
  "user_id": "ObjectId (indexed)",
  "type": "credit | debit",
  "source": "income | expense | subscription | lend | repayment | adjustment",
  "ref_id": "ObjectId (references source document)",
  "amount": "number",
  "balance_after": "number",
  "description": "string",
  "date": "datetime",
  "created_at": "datetime"
}
```

### Expense
```json
{
  "_id": "ObjectId",
  "user_id": "ObjectId (indexed)",
  "title": "string",
  "amount": "number",
  "category_id": "ObjectId",
  "date": "datetime (indexed)",
  "payment_method": "cash | upi | card | netbanking | other",
  "note": "string (optional)",
  "bill_url": "string (optional, Cloudinary URL)",
  "bill_thumbnail_url": "string (optional)",
  "is_recurring": "boolean",
  "recurrence": {
    "cycle": "daily | weekly | monthly | yearly",
    "next_date": "datetime",
    "is_active": "boolean"
  },
  "is_deleted": "boolean (default false)",
  "deleted_at": "datetime (optional)",
  "history": [
    {
      "changed_at": "datetime",
      "changed_field": "string",
      "old_value": "any",
      "new_value": "any"
    }
  ],
  "created_at": "datetime",
  "updated_at": "datetime"
}
```

### ExpenseCategory
```json
{
  "_id": "ObjectId",
  "user_id": "ObjectId (null for default categories)",
  "name": "string",
  "icon": "string (icon key from preset set)",
  "color": "string (hex)",
  "is_default": "boolean",
  "monthly_budget": "number (optional)",
  "created_at": "datetime"
}
```

### Subscription
```json
{
  "_id": "ObjectId",
  "user_id": "ObjectId (indexed)",
  "name": "string",
  "amount": "number",
  "cycle": "weekly | monthly | yearly | custom",
  "cycle_days": "number (only if cycle=custom)",
  "start_date": "datetime",
  "next_billing_date": "datetime (indexed)",
  "category_id": "ObjectId",
  "is_trial": "boolean",
  "trial_end_date": "datetime (optional)",
  "status": "active | paused | cancelled | trial",
  "auto_deduct": "boolean",
  "reminder_days": "[7, 3, 1]",
  "notes": "string (optional)",
  "logo_url": "string (optional)",
  "created_at": "datetime",
  "updated_at": "datetime"
}
```

### Contact
```json
{
  "_id": "ObjectId",
  "user_id": "ObjectId (indexed)",
  "name": "string",
  "phone": "string (E.164 format: +91XXXXXXXXXX)",
  "photo_url": "string (optional)",
  "net_balance": "number (computed field: positive = they owe you)",
  "created_at": "datetime"
}
```

### LedgerEntry
```json
{
  "_id": "ObjectId",
  "user_id": "ObjectId (indexed)",
  "contact_id": "ObjectId (indexed)",
  "direction": "lent | borrowed",
  "amount": "number",
  "date": "datetime",
  "due_date": "datetime (optional)",
  "reason": "string (optional)",
  "status": "pending | partially_settled | settled",
  "settlements": [
    {
      "amount": "number",
      "date": "datetime",
      "note": "string"
    }
  ],
  "remaining_amount": "number",
  "sms_log": [
    {
      "sent_at": "datetime",
      "status": "sent | failed",
      "type": "auto | manual",
      "message_preview": "string"
    }
  ],
  "created_at": "datetime",
  "updated_at": "datetime"
}
```

### IncomeEntry
```json
{
  "_id": "ObjectId",
  "user_id": "ObjectId (indexed)",
  "title": "string",
  "amount": "number",
  "source": "salary | freelance | business | cash | other",
  "date": "datetime",
  "note": "string (optional)",
  "is_recurring": "boolean",
  "recurrence_day": "number (day of month, only if is_recurring)",
  "created_at": "datetime"
}
```

---

## 8. Non-Functional Requirements

### 8.1 Performance
| Metric | Requirement |
|---|---|
| App cold start time | < 2 seconds |
| Home screen render (data loaded) | < 1 second |
| Add expense (save to API) | < 800ms P95 |
| Balance computation | < 100ms (client-side, from Hive) |
| API response time (simple GET) | < 300ms P95 |
| Excel export generation | < 5 seconds for 12 months data |
| Bill image upload | < 3 seconds on 4G |

### 8.2 Availability
- Backend uptime: 99.5% monthly SLA
- Scheduled maintenance window: Sundays 2–4 AM IST
- Graceful degradation: all read operations served from Hive cache when offline

### 8.3 Scalability
- Architecture supports horizontal scaling (stateless FastAPI + Redis session)
- MongoDB Atlas auto-scaling enabled
- Cloudinary handles CDN scaling for images
- Celery workers scaled independently of API workers

### 8.4 Offline Behaviour
| Action | Offline behaviour |
|---|---|
| View home dashboard | Served from Hive cache |
| Add expense | Saved to Hive, queued for sync |
| View expense list | Served from Hive cache |
| Add subscription | Saved to Hive, queued for sync |
| Export Excel | Not available offline (requires API) |
| View borrow/lend | Served from Hive cache |
| Send SMS | Queued, sent on reconnect |

### 8.5 Security Standards
- OWASP Mobile Top 10 compliance
- All data in transit: TLS 1.2+
- All local data: AES-256 encrypted
- Sensitive data in memory: cleared on app background
- No hardcoded secrets in source code (all via environment variables / Firebase Remote Config)

### 8.6 Compatibility
- Android: minimum SDK 23 (Android 6.0 Marshmallow) — covers 95%+ of Indian Android market
- Target SDK: 34 (Android 14)
- Screen sizes: 4.5" to 7" (phone, not tablet-optimised in v1)
- Orientations: portrait only

### 8.7 Localization (v1)
- Language: English only
- Currency: INR (₹) only
- Date format: DD MMM YYYY (e.g. 21 Mar 2026)
- Number format: Indian system (1,00,000 not 100,000)

---

## 9. Screen Inventory

### Authentication Flow
```
SplashScreen
OnboardingScreen (first launch only — 4 steps)
LoginScreen
RegisterScreen
OtpVerificationScreen
ForgotPasswordScreen
ResetPasswordScreen
SetPinScreen
BiometricSetupScreen
InitialBalanceScreen
```

### Main App (Bottom Nav: Home · Expenses · Analytics · Settings)

**Home Tab**
```
HomeScreen
  WalletDetailScreen
    WalletTransactionHistoryScreen
    AddIncomeScreen
    EditIncomeScreen
    WalletAdjustScreen (PIN required)
```

**Expenses Tab**
```
ExpenseListScreen
AddExpenseScreen
EditExpenseScreen
ExpenseDetailScreen
  BillImageViewScreen
CategoryListScreen
AddCategoryScreen
EditCategoryScreen
CategoryDetailScreen (budget + expenses)
RecurringExpenseListScreen
```

**Subscriptions (Floating Action or Nav)**
```
SubscriptionListScreen
AddSubscriptionScreen
EditSubscriptionScreen
SubscriptionDetailScreen
```

**Borrow / Lend Tab (or within Home)**
```
BorrowLendHomeScreen (contact list with net balances)
ContactDetailScreen (full ledger for one contact)
AddContactScreen
EditContactScreen
AddLedgerEntryScreen (borrow or lend)
SettlementScreen
SmsLogScreen
```

**Analytics Tab**
```
AnalyticsScreen (tabs: Overview · Categories · Trends · Subscriptions)
CategoryDrilldownScreen
ExportScreen
  ExcelExportConfigScreen
  PdfReportScreen (rewarded ad gate)
```

**Settings Tab**
```
SettingsScreen
ProfileScreen
ChangePasswordScreen
ChangePinScreen
BiometricSettingsScreen
NotificationPreferencesScreen
SecuritySettingsScreen
DataExportRequestScreen
DeleteAccountScreen
AboutScreen
```

---

## 10. GetX Architecture

### Folder Structure
```
lib/
├── app/
│   ├── bindings/              ← GetX dependency injection bindings
│   ├── routes/                ← GoRouter route definitions + auth guard
│   └── theme/                 ← App theme, colors, typography
├── core/
│   ├── constants/             ← API endpoints, Hive box names, app constants
│   ├── errors/                ← Custom exception classes
│   ├── interceptors/          ← Dio JWT interceptor, logging interceptor
│   ├── services/
│   │   ├── storage_service.dart     ← Hive wrapper
│   │   ├── secure_storage.dart      ← flutter_secure_storage wrapper
│   │   ├── connectivity_service.dart
│   │   └── notification_service.dart
│   └── utils/                 ← Date formatters, currency formatters, validators
├── data/
│   ├── models/                ← @JsonSerializable() models + .g.dart files
│   ├── sources/
│   │   ├── remote/            ← @RestApi() Retrofit interfaces + .g.dart
│   │   └── local/             ← Hive type adapters
│   └── repositories/          ← Repository implementations
├── domain/
│   ├── repositories/          ← Abstract repository interfaces
│   └── usecases/              ← Single-responsibility use case classes
└── presentation/
    ├── controllers/            ← GetX controllers (one per feature)
    ├── screens/                ← Screen widgets
    └── widgets/                ← Reusable UI components
```

### Controller Responsibilities

| Controller | Manages |
|---|---|
| `AuthController` | Login, register, social auth, token refresh, logout |
| `AppLockController` | PIN, biometric, auto-lock timer |
| `WalletController` | Balance (RxDouble), transactions, income, adjustments |
| `ExpenseController` | Expense CRUD, filter state, search, bill upload |
| `CategoryController` | Category list, budget, CRUD |
| `SubscriptionController` | Subscription list, status changes, monthly burn total |
| `BorrowLendController` | Contacts, ledger entries, settlements, SMS |
| `AnalyticsController` | Chart data, date range state, export triggers |
| `NotificationController` | FCM token, preferences, local notification scheduling |
| `SettingsController` | Profile, preferences, security settings |

### Sync Strategy (Offline → Online)

1. Every write (add/edit/delete) saves to Hive first, then fires API call.
2. If API call fails (offline), entry is added to a `pending_sync` Hive box with operation type and payload.
3. `ConnectivityService` listens for network restored event.
4. On reconnect: `SyncService` processes `pending_sync` queue in order, retries each operation.
5. Conflict resolution: server wins for reads, client wins for writes (last-write-wins with timestamp).

---

## 11. Release Roadmap

### Version 1.0 — Play Store Launch
**Goal:** Core finance tracking, Play Store approval, initial user acquisition

Milestone 1 — Foundation (Weeks 1–3)
- Project setup, folder structure, theme system
- Auth flow (register, login, OTP, PIN, biometric)
- GetX routing and dependency injection
- Hive setup, secure storage, Dio + Retrofit config

Milestone 2 — Core Features (Weeks 4–7)
- Wallet engine (balance, income, computation)
- Expense CRUD (full flow, bill image, OCR)
- Category management with budgets
- Offline sync queue

Milestone 3 — New Features (Weeks 8–10)
- Subscription manager + APScheduler reminders
- Borrow/lend tracker + Twilio SMS
- FCM push notifications

Milestone 4 — Analytics + Export (Weeks 11–12)
- Full analytics dashboard (all chart types)
- Excel export + PDF (rewarded ad)

Milestone 5 — Security + Ads + Polish (Weeks 13–14)
- SSL pinning, root detection, AES encryption
- Google AdMob integration (banner + rewarded)
- Crash reporting, remote config
- UI polish, empty states, loading states, error states

Milestone 6 — QA + Launch (Weeks 15–16)
- Full regression testing
- Play Store listing (screenshots, description, privacy policy)
- Staged rollout (10% → 50% → 100%)

### Version 2.0 — AI + Pro Plan (Post-launch, Month 3–6)
- AI spending insights (GPT-4o / Gemini API)
- Smart budget recommendations
- Natural language expense query ("how much did I spend on food last month?")
- Pro subscription tier (₹99/month)
- Multi-currency support
- Family wallet (shared view)
- WhatsApp notification option
- iOS App Store launch
- Regional language support (Hindi, Gujarati)

---

## 12. Risk Register

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| OCR inaccuracy frustrates users | Medium | Medium | Make OCR suggestion dismissible, never auto-apply without user confirmation |
| Twilio SMS fails silently | Low | High | SMS status logged, manual retry available, user notified if all retries fail |
| Play Store policy violation (financial app) | Low | Critical | Review Google Play financial app policy before submission, include required disclosures |
| User sets wrong initial balance | Medium | High | PIN confirmation required, easy adjustment with audit trail |
| APScheduler job misses billing date | Low | High | Add idempotency key to subscription deducts, daily reconciliation job |
| Offline sync conflicts | Medium | Medium | Timestamp-based last-write-wins, conflict shown to user in edge cases |
| AdMob revenue lower than projected | Medium | Low | Rewarded ad conversion optimisation, v2 Pro plan as primary revenue |
| JWT refresh token compromise | Low | Critical | Refresh token rotation on every use, device token binding, anomaly detection |
| Large expense list performance | Low | Medium | Pagination from day 1, Hive indexed queries, lazy loading |
| MongoDB Atlas cold start latency | Low | Medium | Connection pooling via Motor, keep-alive on Railway/Render deployment |

---

*This document is the single source of truth for Expense Tracker v1.0 development. All feature decisions, API contracts, and data models should be validated against this PRD before implementation.*
