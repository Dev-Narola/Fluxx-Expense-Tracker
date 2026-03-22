# MongoDB Schema Design — Flux Finance App
**Database:** `flux_db`
**Driver:** Motor (async) + Beanie ODM
**Version:** 1.0 | Last Updated: March 2026

---

## Table of Contents
1. [Database Overview](#1-database-overview)
2. [Collection: users](#2-collection-users)
3. [Collection: wallet](#3-collection-wallet)
4. [Collection: wallet_transactions](#4-collection-wallet_transactions)
5. [Collection: expenses](#5-collection-expenses)
6. [Collection: expense_categories](#6-collection-expense_categories)
7. [Collection: subscriptions](#7-collection-subscriptions)
8. [Collection: income_entries](#8-collection-income_entries)
9. [Collection: contacts](#9-collection-contacts)
10. [Collection: ledger_entries](#10-collection-ledger_entries)
11. [Relationship Map](#11-relationship-map)
12. [Index Strategy](#12-index-strategy)
13. [Design Decisions](#13-design-decisions)
14. [Beanie Models (Python)](#14-beanie-models-python)
15. [Compass Validation Rules](#15-compass-validation-rules)

---

## 1. Database Overview

```
flux_db
├── users                  ← Core auth + profile + preferences
├── wallet                 ← Initial balance anchor per user
├── wallet_transactions    ← Every credit/debit event (computed balance source)
├── expenses               ← Expense CRUD with bill images + audit trail
├── expense_categories     ← System defaults + user custom categories
├── subscriptions          ← Recurring billing with reminder state
├── income_entries         ← Salary, freelance, cash income
├── contacts               ← Borrow/lend contact book
└── ledger_entries         ← Borrow/lend transactions with settlement log
```

**Redis (not MongoDB) handles:**
- OTP storage (TTL: 10 min, auto-expire)
- JWT refresh token blacklist
- Rate limiting counters
- Celery task queue

---

## 2. Collection: `users`

**One document per registered user.**

```javascript
{
  _id: ObjectId,                       // PK — auto-generated
  email: String,                       // REQUIRED | UNIQUE | INDEXED
  password_hash: String,               // bcrypt hash, null for OAuth users
  name: String,                        // REQUIRED
  phone: String,                       // Optional, E.164 format: +91XXXXXXXXXX
  avatar_url: String,                  // Cloudinary URL or null
  auth_provider: String,               // "email" | "google" | "apple"
  is_email_verified: Boolean,          // REQUIRED, default: false
  pin_hash: String,                    // bcrypt hash of 4/6 digit PIN — ENCRYPTED
  biometric_enabled: Boolean,          // REQUIRED, default: false
  low_balance_threshold: Number,       // REQUIRED, default: 500 (INR)

  notification_preferences: {
    subscription_reminders: Boolean,   // default: true
    budget_alerts: Boolean,            // default: true
    low_balance: Boolean,              // default: true
    daily_summary: Boolean,            // default: false
    quiet_hours_start: String,         // "22:00" (HH:MM)
    quiet_hours_end: String,           // "08:00" (HH:MM)
    sms_auto_send: Boolean,            // default: true
  },

  fcm_tokens: [String],                // Array of FCM device tokens (multi-device)
  is_active: Boolean,                  // REQUIRED, default: true (false = deleted)
  deleted_at: Date,                    // Set when is_active = false
  last_login: Date,
  created_at: Date,                    // REQUIRED | INDEXED
  updated_at: Date,                    // REQUIRED
}
```

**Indexes:**
```javascript
db.users.createIndex({ email: 1 }, { unique: true })
db.users.createIndex({ created_at: -1 })
db.users.createIndex({ auth_provider: 1 })
db.users.createIndex({ is_active: 1 })
```

**Enum values:**
- `auth_provider`: `"email"` | `"google"` | `"apple"`

---

## 3. Collection: `wallet`

**Exactly one document per user. Stores the initial balance anchor only.**

> The actual current balance is always computed from `wallet_transactions`, never stored here. This prevents corruption on edit/delete.

```javascript
{
  _id: ObjectId,
  user_id: ObjectId,                   // REQUIRED | UNIQUE | FK → users._id | INDEXED
  initial_balance: Number,             // REQUIRED — encrypted at rest in Atlas
  initial_balance_set_at: Date,        // REQUIRED — timestamp of onboarding setup
  currency: String,                    // REQUIRED, default: "INR"
  created_at: Date,                    // REQUIRED
  updated_at: Date,                    // REQUIRED
}
```

**Indexes:**
```javascript
db.wallet.createIndex({ user_id: 1 }, { unique: true })
```

---

## 4. Collection: `wallet_transactions`

**Every financial event that changes the user's balance. This is the single source of truth for balance computation.**

```javascript
{
  _id: ObjectId,
  user_id: ObjectId,                   // REQUIRED | FK → users._id | INDEXED

  type: String,                        // REQUIRED | INDEXED — "credit" | "debit"

  source: String,                      // REQUIRED — what caused this transaction:
                                       // "income" | "expense" | "subscription" |
                                       // "lent" | "repayment_received" | "adjustment"

  ref_id: ObjectId,                    // FK to source document (polymorphic):
                                       // → income_entries._id  (source=income)
                                       // → expenses._id        (source=expense)
                                       // → subscriptions._id   (source=subscription)
                                       // → ledger_entries._id  (source=lent/repayment)
                                       // null for adjustments

  amount: Number,                      // REQUIRED — always positive
  balance_after: Number,               // REQUIRED — snapshot of balance after this tx
  description: String,                 // Human-readable label
  date: Date,                          // REQUIRED | INDEXED — event date (not created_at)
  created_at: Date,                    // REQUIRED — server insert time
}
```

**Balance formula:**
```
current_balance =
  wallet.initial_balance
  + SUM(wallet_transactions WHERE type="credit" AND user_id=X)
  - SUM(wallet_transactions WHERE type="debit"  AND user_id=X)
```

**Indexes:**
```javascript
db.wallet_transactions.createIndex({ user_id: 1 })
db.wallet_transactions.createIndex({ user_id: 1, date: -1 })        // timeline query
db.wallet_transactions.createIndex({ user_id: 1, type: 1 })         // credit/debit filter
db.wallet_transactions.createIndex({ user_id: 1, source: 1 })       // by source type
db.wallet_transactions.createIndex({ ref_id: 1 })                   // reverse lookup
```

**Enum values:**
- `type`: `"credit"` | `"debit"`
- `source`: `"income"` | `"expense"` | `"subscription"` | `"lent"` | `"repayment_received"` | `"adjustment"`

---

## 5. Collection: `expenses`

**Each expense entry with optional bill image, audit history, and soft delete.**

```javascript
{
  _id: ObjectId,
  user_id: ObjectId,                   // REQUIRED | FK → users._id | INDEXED
  title: String,                       // REQUIRED | TEXT INDEXED
  amount: Number,                      // REQUIRED — positive decimal
  category_id: ObjectId,               // REQUIRED | FK → expense_categories._id | INDEXED
  date: Date,                          // REQUIRED | INDEXED — when expense occurred
  payment_method: String,              // REQUIRED | INDEXED
  note: String,                        // Optional, max 200 chars
  bill_url: String,                    // Cloudinary URL — full image
  bill_thumbnail_url: String,          // Cloudinary URL — compressed thumbnail

  is_recurring: Boolean,               // REQUIRED, default: false
  recurrence: {                        // Present only if is_recurring=true
    cycle: String,                     // "daily" | "weekly" | "monthly" | "yearly"
    next_date: Date,                   // Next scheduled creation date
    is_active: Boolean,                // Can pause recurring without deleting
  },

  is_deleted: Boolean,                 // REQUIRED | INDEXED, default: false
  deleted_at: Date,                    // Set on soft delete — TTL index triggers hard delete after 30d

  history: [                           // Embedded audit trail
    {
      changed_at: Date,
      changed_by: ObjectId,            // user_id (for future multi-user)
      changed_field: String,
      old_value: Mixed,
      new_value: Mixed,
    }
  ],

  created_at: Date,                    // REQUIRED | INDEXED
  updated_at: Date,                    // REQUIRED
}
```

**Indexes:**
```javascript
db.expenses.createIndex({ user_id: 1 })
db.expenses.createIndex({ user_id: 1, date: -1 })
db.expenses.createIndex({ user_id: 1, category_id: 1 })
db.expenses.createIndex({ user_id: 1, is_deleted: 1 })
db.expenses.createIndex({ user_id: 1, payment_method: 1 })
db.expenses.createIndex({ title: "text", note: "text" })            // full-text search
db.expenses.createIndex({ deleted_at: 1 }, { expireAfterSeconds: 2592000 })  // 30-day TTL
db.expenses.createIndex({ user_id: 1, is_recurring: 1 })
```

**Enum values:**
- `payment_method`: `"cash"` | `"upi"` | `"card"` | `"netbanking"` | `"other"`
- `recurrence.cycle`: `"daily"` | `"weekly"` | `"monthly"` | `"yearly"`

---

## 6. Collection: `expense_categories`

**System defaults (user_id = null) + user-created custom categories.**

```javascript
{
  _id: ObjectId,
  user_id: ObjectId,                   // FK → users._id | null for system defaults | INDEXED
  name: String,                        // REQUIRED — e.g. "Food", "Transport"
  icon: String,                        // REQUIRED — emoji key e.g. "🍕" or icon name
  color: String,                       // REQUIRED — hex e.g. "#FF5A5A"
  is_default: Boolean,                 // REQUIRED | INDEXED — true = system category
  monthly_budget: Number,              // Optional — user-set monthly spending limit (INR)
  created_at: Date,                    // REQUIRED
}
```

**System-seeded defaults:**
```javascript
[
  { name: "Food",          icon: "🍕", color: "#FF6B6B", is_default: true, user_id: null },
  { name: "Transport",     icon: "🚗", color: "#4ECDC4", is_default: true, user_id: null },
  { name: "Shopping",      icon: "🛒", color: "#45B7D1", is_default: true, user_id: null },
  { name: "Health",        icon: "💊", color: "#96CEB4", is_default: true, user_id: null },
  { name: "Entertainment", icon: "🎬", color: "#FFEAA7", is_default: true, user_id: null },
  { name: "Bills",         icon: "⚡", color: "#DDA0DD", is_default: true, user_id: null },
  { name: "Education",     icon: "📚", color: "#98D8C8", is_default: true, user_id: null },
  { name: "Other",         icon: "📦", color: "#B4B2A9", is_default: true, user_id: null },
]
```

**Indexes:**
```javascript
db.expense_categories.createIndex({ user_id: 1 })
db.expense_categories.createIndex({ is_default: 1 })
db.expense_categories.createIndex({ user_id: 1, is_default: 1 })
db.expense_categories.createIndex({ user_id: 1, name: 1 }, { unique: true, sparse: true })
```

---

## 7. Collection: `subscriptions`

**Each recurring billing subscription with full lifecycle state and reminder config.**

```javascript
{
  _id: ObjectId,
  user_id: ObjectId,                   // REQUIRED | FK → users._id | INDEXED
  name: String,                        // REQUIRED — e.g. "Netflix", "Gym Membership"
  amount: Number,                      // REQUIRED — billing amount in INR
  cycle: String,                       // REQUIRED — billing frequency
  cycle_days: Number,                  // Only present when cycle = "custom"
  start_date: Date,                    // REQUIRED — first billing date
  next_billing_date: Date,             // REQUIRED | INDEXED — always kept current by APScheduler
  category_id: ObjectId,               // FK → expense_categories._id (optional)
  is_trial: Boolean,                   // REQUIRED, default: false
  trial_end_date: Date,                // Required when is_trial = true
  status: String,                      // REQUIRED | INDEXED

  auto_deduct: Boolean,                // REQUIRED, default: true
                                       // If true: creates expense + wallet_transaction on billing date

  reminder_days: [Number],             // REQUIRED, default: [7, 3, 1]
                                       // Days before next_billing_date to send push notification

  notes: String,                       // Optional user notes
  logo_url: String,                    // Brand logo URL (auto-fetched or null)
  created_at: Date,                    // REQUIRED
  updated_at: Date,                    // REQUIRED
}
```

**APScheduler daily job logic:**
```python
# Runs at 09:00 AM daily
# Query 1: Regular reminders
db.subscriptions.find({
  status: { $in: ["active", "trial"] },
  user_id: { $exists: true },
  $expr: {
    $in: [
      { $dateDiff: { startDate: "$$NOW", endDate: "$next_billing_date", unit: "day" } },
      "$reminder_days"
    ]
  }
})

# Query 2: Trial ending alerts (separate reminder cadence)
db.subscriptions.find({
  is_trial: true,
  status: "trial",
  trial_end_date: {
    $gte: ISODate("today"),
    $lte: ISODate("today+7days")
  }
})

# Query 3: Auto-deduct on billing date
db.subscriptions.find({
  auto_deduct: true,
  status: "active",
  next_billing_date: { $lte: ISODate("today+1day") }
})
```

**Indexes:**
```javascript
db.subscriptions.createIndex({ user_id: 1 })
db.subscriptions.createIndex({ user_id: 1, status: 1 })
db.subscriptions.createIndex({ next_billing_date: 1 })              // scheduler scan
db.subscriptions.createIndex({ status: 1, next_billing_date: 1 })  // compound scheduler
db.subscriptions.createIndex({ user_id: 1, is_trial: 1 })
db.subscriptions.createIndex({ trial_end_date: 1 }, { sparse: true })
```

**Enum values:**
- `cycle`: `"weekly"` | `"monthly"` | `"yearly"` | `"custom"`
- `status`: `"active"` | `"trial"` | `"paused"` | `"cancelled"`

---

## 8. Collection: `income_entries`

**All money credited to the user (salary, freelance, cash, etc.).**

```javascript
{
  _id: ObjectId,
  user_id: ObjectId,                   // REQUIRED | FK → users._id | INDEXED
  title: String,                       // REQUIRED — e.g. "Salary - March"
  amount: Number,                      // REQUIRED — positive
  source: String,                      // REQUIRED | INDEXED
  date: Date,                          // REQUIRED | INDEXED — when money was received
  note: String,                        // Optional
  is_recurring: Boolean,               // REQUIRED, default: false
  recurrence_day: Number,              // Day of month (1–31) for monthly recurring
  created_at: Date,                    // REQUIRED
}
```

**Indexes:**
```javascript
db.income_entries.createIndex({ user_id: 1 })
db.income_entries.createIndex({ user_id: 1, date: -1 })
db.income_entries.createIndex({ user_id: 1, source: 1 })
db.income_entries.createIndex({ user_id: 1, is_recurring: 1 })
```

**Enum values:**
- `source`: `"salary"` | `"freelance"` | `"business"` | `"cash"` | `"other"`

---

## 9. Collection: `contacts`

**User's personal contact book for borrow/lend tracking. Not synced from device contacts.**

```javascript
{
  _id: ObjectId,
  user_id: ObjectId,                   // REQUIRED | FK → users._id | INDEXED
  name: String,                        // REQUIRED
  phone: String,                       // REQUIRED | INDEXED — E.164: +91XXXXXXXXXX
  photo_url: String,                   // Cloudinary URL or null
  net_balance: Number,                 // Computed field (positive = they owe you, negative = you owe them)
                                       // Updated on every ledger entry/settlement
  created_at: Date,                    // REQUIRED
}
```

> `net_balance` is a denormalized computed field updated on every ledger write for fast home screen rendering. Source of truth remains `ledger_entries`.

**Indexes:**
```javascript
db.contacts.createIndex({ user_id: 1 })
db.contacts.createIndex({ user_id: 1, phone: 1 }, { unique: true })  // no duplicate contacts per user
db.contacts.createIndex({ user_id: 1, net_balance: -1 })             // sort by amount owed
db.contacts.createIndex({ name: "text" })                            // search by name
```

---

## 10. Collection: `ledger_entries`

**Each borrow/lend transaction with embedded settlement history and SMS log.**

```javascript
{
  _id: ObjectId,
  user_id: ObjectId,                   // REQUIRED | FK → users._id | INDEXED
  contact_id: ObjectId,                // REQUIRED | FK → contacts._id | INDEXED
  direction: String,                   // REQUIRED | INDEXED — "lent" | "borrowed"
  amount: Number,                      // REQUIRED — original full amount
  date: Date,                          // REQUIRED | INDEXED — transaction date
  due_date: Date,                      // Optional — expected repayment date
  reason: String,                      // Optional — e.g. "Train ticket money"
  status: String,                      // REQUIRED | INDEXED
  remaining_amount: Number,            // REQUIRED — decreases with each settlement

  settlements: [                       // Embedded array — partial/full repayments
    {
      _id: ObjectId,
      amount: Number,                  // Amount settled in this payment
      date: Date,                      // When settlement was recorded
      note: String,                    // Optional
      wallet_tx_id: ObjectId,          // FK → wallet_transactions._id (if auto-deducted)
    }
  ],

  sms_log: [                           // Embedded array — all SMS events for this entry
    {
      sent_at: Date,
      status: String,                  // "sent" | "failed" | "pending"
      type: String,                    // "auto" | "manual"
      twilio_sid: String,              // Twilio message SID for tracking
      message_preview: String,         // First 80 chars of SMS text
    }
  ],

  created_at: Date,                    // REQUIRED | INDEXED
  updated_at: Date,                    // REQUIRED
}
```

**SMS message templates:**
```
# On lend:
"Hi {contact_name}, {user_name} has recorded lending ₹{amount} to you on {date}.
Reason: {reason}. — Flux App"

# On borrow:
"Hi {contact_name}, {user_name} has recorded borrowing ₹{amount} from you on {date}.
Reason: {reason}. — Flux App"

# On settlement:
"Hi {contact_name}, {user_name} has recorded a repayment of ₹{settlement_amount}.
Remaining balance: ₹{remaining_amount}. — Flux App"
```

**Indexes:**
```javascript
db.ledger_entries.createIndex({ user_id: 1 })
db.ledger_entries.createIndex({ user_id: 1, contact_id: 1 })
db.ledger_entries.createIndex({ user_id: 1, status: 1 })
db.ledger_entries.createIndex({ contact_id: 1, direction: 1 })
db.ledger_entries.createIndex({ due_date: 1 }, { sparse: true })    // reminder queries
db.ledger_entries.createIndex({ user_id: 1, date: -1 })
```

**Enum values:**
- `direction`: `"lent"` | `"borrowed"`
- `status`: `"pending"` | `"partially_settled"` | `"settled"`
- `sms_log.status`: `"sent"` | `"failed"` | `"pending"`
- `sms_log.type`: `"auto"` | `"manual"`

---

## 11. Relationship Map

```
users (1)
  ├──────── wallet (1:1)                     user_id → users._id
  ├──────── wallet_transactions (1:N)        user_id → users._id
  ├──────── expenses (1:N)                   user_id → users._id
  │            └── expense_categories (N:1)  category_id → expense_categories._id
  ├──────── expense_categories (1:N)         user_id → users._id  (null = defaults)
  ├──────── subscriptions (1:N)              user_id → users._id
  │            └── expense_categories (N:1)  category_id → expense_categories._id
  ├──────── income_entries (1:N)             user_id → users._id
  ├──────── contacts (1:N)                   user_id → users._id
  └──────── ledger_entries (1:N)             user_id → users._id
               └── contacts (N:1)           contact_id → contacts._id

wallet_transactions (polymorphic ref_id):
  ref_id → expenses._id         when source = "expense"
  ref_id → income_entries._id   when source = "income"
  ref_id → subscriptions._id    when source = "subscription"
  ref_id → ledger_entries._id   when source = "lent" | "repayment_received"
```

---

## 12. Index Strategy

### Compound Index Priority

| Collection | Index | Reason |
|---|---|---|
| `expenses` | `(user_id, date DESC)` | Home screen timeline query |
| `expenses` | `(user_id, is_deleted)` | All list queries filter deleted |
| `expenses` | `(title, note) TEXT` | Search feature |
| `subscriptions` | `(status, next_billing_date)` | APScheduler daily scan |
| `wallet_transactions` | `(user_id, date DESC)` | Balance history chart |
| `ledger_entries` | `(user_id, contact_id)` | Contact ledger view |
| `contacts` | `(user_id, phone) UNIQUE` | Prevent duplicate contacts |

### TTL Indexes

| Collection | Field | TTL | Purpose |
|---|---|---|---|
| `expenses` | `deleted_at` | 30 days | Hard-delete soft-deleted expenses |

### Text Indexes

| Collection | Fields | Purpose |
|---|---|---|
| `expenses` | `title, note` | Full-text search on expense list |
| `contacts` | `name` | Contact search |

---

## 13. Design Decisions

### Why computed balance (not stored)?
Storing a running balance total is the most common MongoDB mistake in finance apps. If a user edits a 3-month-old expense from ₹500 to ₹1,000, you'd need to update the stored balance and reprocess every subsequent transaction. With a computed balance from `wallet_transactions`, editing any historical record automatically corrects the balance on next query. The performance cost is negligible with proper indexes.

### Why embed settlements in ledger_entries?
Settlements are always read together with their parent ledger entry. The maximum number of settlements per entry is realistically 10–20 (a ₹5,000 loan might be repaid over 5 installments). Embedding avoids a join and keeps reads fast.

### Why embed expense history (audit trail)?
Audit trail entries are small (4 fields each) and only ever read alongside the parent expense (e.g. on the expense detail screen). Embedding is cleaner than a separate collection with a foreign key.

### Why denormalize `contacts.net_balance`?
The home borrow/lend screen needs to show all contacts sorted by net balance. Computing this from all ledger entries for all contacts on every screen load would be expensive. We accept the write overhead of updating `net_balance` on every ledger write (one extra `$inc` operation) in exchange for a fast, index-sortable read.

### Why `user_id: null` for default categories?
System categories are seeded once on deploy and shared across all users. Querying for a user's categories = `{ user_id: { $in: [userId, null] } }`. This avoids duplicating 8 category documents per user on registration.

### SMS via Twilio (server-side), not device SMS
Device SMS (via `telephony` packages) requires `SEND_SMS` permission which triggers Play Store policy review for financial apps. Twilio server-side sending bypasses this, works with DND numbers, and gives us a delivery receipt log.

### PIN/password never in MongoDB
PIN hashes and password hashes are stored in MongoDB but the plaintext or pre-hash values never touch the DB. bcrypt is applied server-side before any write. OTPs live only in Redis with a 10-minute TTL.

---

## 14. Beanie Models (Python)

```python
from beanie import Document, Link, Indexed
from pydantic import Field, EmailStr
from typing import Optional, List
from datetime import datetime
from enum import Enum


class AuthProvider(str, Enum):
    EMAIL = "email"
    GOOGLE = "google"
    APPLE = "apple"


class NotificationPreferences(BaseModel):
    subscription_reminders: bool = True
    budget_alerts: bool = True
    low_balance: bool = True
    daily_summary: bool = False
    quiet_hours_start: str = "22:00"
    quiet_hours_end: str = "08:00"
    sms_auto_send: bool = True


class User(Document):
    email: Indexed(EmailStr, unique=True)
    password_hash: Optional[str] = None
    name: str
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    auth_provider: AuthProvider = AuthProvider.EMAIL
    is_email_verified: bool = False
    pin_hash: str
    biometric_enabled: bool = False
    low_balance_threshold: float = 500.0
    notification_preferences: NotificationPreferences = Field(
        default_factory=NotificationPreferences
    )
    fcm_tokens: List[str] = []
    is_active: bool = True
    deleted_at: Optional[datetime] = None
    last_login: Optional[datetime] = None
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "users"
        indexes = [
            [("email", 1)],
            [("created_at", -1)],
            [("is_active", 1)],
        ]


class Wallet(Document):
    user_id: Indexed(PydanticObjectId, unique=True)
    initial_balance: float
    initial_balance_set_at: datetime
    currency: str = "INR"
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "wallet"


class WalletTransactionType(str, Enum):
    CREDIT = "credit"
    DEBIT = "debit"


class WalletTransactionSource(str, Enum):
    INCOME = "income"
    EXPENSE = "expense"
    SUBSCRIPTION = "subscription"
    LENT = "lent"
    REPAYMENT_RECEIVED = "repayment_received"
    ADJUSTMENT = "adjustment"


class WalletTransaction(Document):
    user_id: Indexed(PydanticObjectId)
    type: WalletTransactionType
    source: WalletTransactionSource
    ref_id: Optional[PydanticObjectId] = None
    amount: float
    balance_after: float
    description: Optional[str] = None
    date: Indexed(datetime)
    created_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "wallet_transactions"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("date", -1)],
            [("user_id", 1), ("type", 1)],
            [("ref_id", 1)],
        ]


class PaymentMethod(str, Enum):
    CASH = "cash"
    UPI = "upi"
    CARD = "card"
    NETBANKING = "netbanking"
    OTHER = "other"


class RecurrenceCycle(str, Enum):
    DAILY = "daily"
    WEEKLY = "weekly"
    MONTHLY = "monthly"
    YEARLY = "yearly"


class Recurrence(BaseModel):
    cycle: RecurrenceCycle
    next_date: datetime
    is_active: bool = True


class ExpenseHistoryEntry(BaseModel):
    changed_at: datetime
    changed_field: str
    old_value: Any
    new_value: Any


class Expense(Document):
    user_id: Indexed(PydanticObjectId)
    title: str
    amount: float
    category_id: PydanticObjectId
    date: Indexed(datetime)
    payment_method: PaymentMethod
    note: Optional[str] = None
    bill_url: Optional[str] = None
    bill_thumbnail_url: Optional[str] = None
    is_recurring: bool = False
    recurrence: Optional[Recurrence] = None
    is_deleted: bool = False
    deleted_at: Optional[datetime] = None
    history: List[ExpenseHistoryEntry] = []
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "expenses"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("date", -1)],
            [("user_id", 1), ("is_deleted", 1)],
            [("user_id", 1), ("category_id", 1)],
            [("deleted_at", 1)],    # TTL index set separately
        ]


class SubscriptionStatus(str, Enum):
    ACTIVE = "active"
    TRIAL = "trial"
    PAUSED = "paused"
    CANCELLED = "cancelled"


class SubscriptionCycle(str, Enum):
    WEEKLY = "weekly"
    MONTHLY = "monthly"
    YEARLY = "yearly"
    CUSTOM = "custom"


class Subscription(Document):
    user_id: Indexed(PydanticObjectId)
    name: str
    amount: float
    cycle: SubscriptionCycle
    cycle_days: Optional[int] = None
    start_date: datetime
    next_billing_date: Indexed(datetime)
    category_id: Optional[PydanticObjectId] = None
    is_trial: bool = False
    trial_end_date: Optional[datetime] = None
    status: SubscriptionStatus = SubscriptionStatus.ACTIVE
    auto_deduct: bool = True
    reminder_days: List[int] = [7, 3, 1]
    notes: Optional[str] = None
    logo_url: Optional[str] = None
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "subscriptions"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("status", 1)],
            [("next_billing_date", 1)],
            [("status", 1), ("next_billing_date", 1)],
        ]


class IncomeSource(str, Enum):
    SALARY = "salary"
    FREELANCE = "freelance"
    BUSINESS = "business"
    CASH = "cash"
    OTHER = "other"


class IncomeEntry(Document):
    user_id: Indexed(PydanticObjectId)
    title: str
    amount: float
    source: IncomeSource
    date: Indexed(datetime)
    note: Optional[str] = None
    is_recurring: bool = False
    recurrence_day: Optional[int] = None
    created_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "income_entries"


class Contact(Document):
    user_id: Indexed(PydanticObjectId)
    name: str
    phone: str
    photo_url: Optional[str] = None
    net_balance: float = 0.0
    created_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "contacts"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("phone", 1)],     # unique constraint in Compass
            [("user_id", 1), ("net_balance", -1)],
        ]


class LedgerDirection(str, Enum):
    LENT = "lent"
    BORROWED = "borrowed"


class LedgerStatus(str, Enum):
    PENDING = "pending"
    PARTIALLY_SETTLED = "partially_settled"
    SETTLED = "settled"


class Settlement(BaseModel):
    amount: float
    date: datetime
    note: Optional[str] = None
    wallet_tx_id: Optional[PydanticObjectId] = None


class SmsLog(BaseModel):
    sent_at: datetime
    status: str                        # "sent" | "failed" | "pending"
    type: str                          # "auto" | "manual"
    twilio_sid: Optional[str] = None
    message_preview: Optional[str] = None


class LedgerEntry(Document):
    user_id: Indexed(PydanticObjectId)
    contact_id: Indexed(PydanticObjectId)
    direction: LedgerDirection
    amount: float
    date: Indexed(datetime)
    due_date: Optional[datetime] = None
    reason: Optional[str] = None
    status: LedgerStatus = LedgerStatus.PENDING
    remaining_amount: float
    settlements: List[Settlement] = []
    sms_log: List[SmsLog] = []
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

    class Settings:
        name = "ledger_entries"
        indexes = [
            [("user_id", 1)],
            [("user_id", 1), ("contact_id", 1)],
            [("user_id", 1), ("status", 1)],
            [("due_date", 1)],
        ]
```

---

## 15. Compass Validation Rules

Paste these JSON Schema rules into **MongoDB Compass → Collection → Validation** for each collection.

### users validation
```json
{
  "$jsonSchema": {
    "bsonType": "object",
    "required": ["email", "name", "auth_provider", "is_email_verified", "pin_hash", "biometric_enabled", "low_balance_threshold", "is_active", "created_at", "updated_at"],
    "properties": {
      "email": { "bsonType": "string", "pattern": "^[^@]+@[^@]+\\.[^@]+$" },
      "name": { "bsonType": "string", "minLength": 1, "maxLength": 100 },
      "auth_provider": { "bsonType": "string", "enum": ["email", "google", "apple"] },
      "is_email_verified": { "bsonType": "bool" },
      "biometric_enabled": { "bsonType": "bool" },
      "low_balance_threshold": { "bsonType": "number", "minimum": 0 },
      "is_active": { "bsonType": "bool" },
      "fcm_tokens": { "bsonType": "array", "items": { "bsonType": "string" } }
    }
  }
}
```

### expenses validation
```json
{
  "$jsonSchema": {
    "bsonType": "object",
    "required": ["user_id", "title", "amount", "category_id", "date", "payment_method", "is_recurring", "is_deleted", "created_at", "updated_at"],
    "properties": {
      "amount": { "bsonType": "number", "minimum": 0.01 },
      "payment_method": { "bsonType": "string", "enum": ["cash", "upi", "card", "netbanking", "other"] },
      "is_deleted": { "bsonType": "bool" },
      "is_recurring": { "bsonType": "bool" },
      "note": { "bsonType": "string", "maxLength": 200 },
      "title": { "bsonType": "string", "minLength": 1, "maxLength": 150 }
    }
  }
}
```

### subscriptions validation
```json
{
  "$jsonSchema": {
    "bsonType": "object",
    "required": ["user_id", "name", "amount", "cycle", "start_date", "next_billing_date", "status", "auto_deduct", "reminder_days", "created_at", "updated_at"],
    "properties": {
      "amount": { "bsonType": "number", "minimum": 0.01 },
      "cycle": { "bsonType": "string", "enum": ["weekly", "monthly", "yearly", "custom"] },
      "status": { "bsonType": "string", "enum": ["active", "trial", "paused", "cancelled"] },
      "auto_deduct": { "bsonType": "bool" },
      "reminder_days": { "bsonType": "array", "items": { "bsonType": "int", "minimum": 1 } }
    }
  }
}
```

### ledger_entries validation
```json
{
  "$jsonSchema": {
    "bsonType": "object",
    "required": ["user_id", "contact_id", "direction", "amount", "date", "status", "remaining_amount", "created_at", "updated_at"],
    "properties": {
      "direction": { "bsonType": "string", "enum": ["lent", "borrowed"] },
      "status": { "bsonType": "string", "enum": ["pending", "partially_settled", "settled"] },
      "amount": { "bsonType": "number", "minimum": 0.01 },
      "remaining_amount": { "bsonType": "number", "minimum": 0 }
    }
  }
}
```

---

## Quick Reference — All Enum Values

| Collection | Field | Values |
|---|---|---|
| users | auth_provider | `email` · `google` · `apple` |
| wallet_transactions | type | `credit` · `debit` |
| wallet_transactions | source | `income` · `expense` · `subscription` · `lent` · `repayment_received` · `adjustment` |
| expenses | payment_method | `cash` · `upi` · `card` · `netbanking` · `other` |
| expenses | recurrence.cycle | `daily` · `weekly` · `monthly` · `yearly` |
| subscriptions | cycle | `weekly` · `monthly` · `yearly` · `custom` |
| subscriptions | status | `active` · `trial` · `paused` · `cancelled` |
| income_entries | source | `salary` · `freelance` · `business` · `cash` · `other` |
| ledger_entries | direction | `lent` · `borrowed` |
| ledger_entries | status | `pending` · `partially_settled` · `settled` |
| ledger_entries | sms_log.status | `sent` · `failed` · `pending` |
| ledger_entries | sms_log.type | `auto` · `manual` |

---

*This schema is optimized for the Flux app v1.0 feature set. All collections use ObjectId as primary key. All monetary values stored as `Number` (float64) in INR. Timezone: all dates stored as UTC, converted to IST at application layer.*
