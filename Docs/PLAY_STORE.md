# Flux — Google Play release pack

Everything to paste into Play Console, in the order Play Console asks for it.
Compliance background: `Docs/COMPLIANCE.md`. Build and signing basics: `Docs/LAUNCH_CHECKLIST.md`.

Package: `com.flux.finance.flux` · Category: **Finance** · Ads: **No** · Price: **Free** (with in-app subscription)

---

## 1. Signing (once, then keep forever)

`Mobile/android/app/upload-keystore.jks` exists. Create `Mobile/android/key.properties` yourself
(it's gitignored; never paste the passwords anywhere else):

```properties
storePassword=<the keystore password you chose>
keyPassword=<the key password>
keyAlias=upload
storeFile=upload-keystore.jks
```

- Back up `upload-keystore.jks` and the passwords in two places (e.g. a password manager and an offline drive).
- Turn on **Play App Signing** when you upload the first bundle (Play Console suggests it).
- Firebase → Project settings → Android app → **Add fingerprint**, for both:
  - your upload key: `cd Mobile/android` then `./gradlew signingReport` (SHA-1 and SHA-256 under `release`);
  - Google's app-signing key: Play Console → Test and release → App integrity → App signing.
  Without both, Google sign-in fails for people who install from Play.
- Version: `version: 1.0.0+1` in `Mobile/pubspec.yaml`. Raise the number after `+` for every upload.
- Build: `cd Mobile` then `flutter build appbundle --release` → `build/app/outputs/bundle/release/app-release.aab`.

---

## 2. Store listing

**App name** (30 max)
```
Flux: Expense & Lend Tracker
```

**Short description** (80 max)
```
Track spending, read bank SMS, scan bills and keep a ledger of money you lend.
```

**Full description** (4000 max)
```
Flux keeps all your money in one place: what you spend, what you earn, and what friends owe you.

ADD EXPENSES WITHOUT TYPING
• Bank SMS: with your permission, Flux reads bank and UPI messages and suggests the expense. You choose what to add. Personal messages and OTPs never leave your phone.
• Bill scan: snap a bill and Flux reads the amount and shop.
• Bank statements: import PDF, Excel or CSV statements, even password-protected PDFs.

BORROW & LEND
• Record money you lend or borrow, with due dates and part payments.
• Flux texts the other person a record of it, or lets you send the same text from your phone.
• Friends who use Flux can share one ledger with you, so you both see the same numbers.

SEE WHERE IT GOES
• Wallets for cash, bank and cards, with balances that update as you add.
• Budgets by category, alerts when you're close, and a monthly summary.
• Subscriptions and recurring bills, with reminders before they're due.
• Charts by category, merchant and month.

PRIVATE BY DESIGN
• No ads, no advertising ID, and your data is never sold.
• App lock with PIN or fingerprint, encrypted storage, screenshots blocked.
• Export everything (CSV, Excel, PDF) or delete your account in the app at any time.

WORKS WHERE YOU ARE
• Any currency, phone numbers from any country, reminders in your time zone.

FREE, WITH FLUX PRO IF YOU WANT IT
Every feature is free. Flux SMS and bill scans cost money to run, so the free plan includes a monthly allowance. Flux Pro removes the limits.

Flux is not a bank and doesn't move money. It's for people aged 18 and over.
```

**Graphics** (in `Docs/play_assets/`)
- App icon 512×512: `icon_512.png`
- Feature graphic 1024×500: `feature_graphic.png`
- Phone screenshots: you need 2–8 from a real phone (1080×1920 or similar). Suggested: Dashboard, Add expense,
  Bank SMS suggestion, Borrow & lend ledger, Analytics, Wallets. Flux blocks screenshots, so for a
  screenshot build only, comment out the `FLAG_SECURE` line in `MainActivity.kt`, run `flutter run`,
  take them, and put the line back before building the release.

**Contact details**: support email = the address in Render's `EMAIL_FROM`. Website (optional): the privacy URL.

---

## 3. App content (Policy → App content)

| Form | Answer |
|---|---|
| Privacy policy | `https://flux-api-4vx2.onrender.com/privacy` |
| Ads | No, my app does not contain ads |
| App access | All or some functionality is restricted → add the reviewer login (section 6) |
| Content rating | Questionnaire: category "Utility, productivity, communication or other". No violence, sex, drugs, gambling. "Can users interact or share content?" **Yes** (linked users share ledger entries; SMS to contacts). "Shares user location?" No. "Digital purchases?" **Yes** |
| Target audience | **18 and over** only. Not designed for children |
| News app | No |
| COVID-19 | No |
| Data safety | Section 4 |
| Government app | No |
| Financial features | "My app provides…": **Personal finance / money management (budgeting, expense tracking)**. Not a loan, banking, payments, crypto or trading app |
| Health | No |
| Account deletion | In app: Settings → Delete account. Web link: `https://flux-api-4vx2.onrender.com/privacy#delete-account` |
| Permissions declaration (SMS) | Section 5 |

---

## 4. Data safety answers

- Does your app collect or share any of the required user data types? **Yes**
- Is all data encrypted in transit? **Yes**
- Do you provide a way for users to request deletion? **Yes**
- Shared with third parties: **None.** (Service providers processing for Flux don't count; SMS to a
  contact is a user-initiated transfer.)

| Data type | Collected | Optional? | Ephemeral? | Purposes |
|---|---|---|---|---|
| Personal info → Name | Yes | Required | No | App functionality, Account management |
| Personal info → Email address | Yes | Required | No | App functionality, Account management |
| Personal info → User IDs | Yes | Required | No | App functionality, Account management |
| Personal info → Phone number | Yes | Optional | No | App functionality |
| Financial info → Purchase history | Yes (Flux Pro) | Optional | No | App functionality |
| Financial info → Other financial info | Yes (transactions you add) | Required | No | App functionality |
| Messages → SMS or MMS | Yes (bank SMS only) | Optional | **Yes** | App functionality |
| Photos and videos → Photos | Yes (bills, profile) | Optional | No | App functionality |
| Files and docs | Yes (statements) | Optional | **Yes** | App functionality |
| Contacts | Yes (only those picked) | Optional | No | App functionality |
| App activity → App interactions | Yes | Optional | No | Analytics |
| App info and performance → Crash logs, Diagnostics | Yes | Optional | No | Analytics |
| Device or other IDs | Yes (push token) | Required | No | App functionality |
| Location, Health, Audio, Calendar, Web history | No | | | |

---

## 5. SMS permissions declaration

- Core functionality: **SMS-based money management**
- Description (paste):
```
Flux is a personal expense tracker. With the user's permission, it reads incoming bank and UPI transaction SMS (debits and credits) to suggest an expense or income entry, which the user reviews and chooses to add. Before Android's permission prompt, Flux shows a screen explaining what is read and why. Messages from personal phone numbers and one-time passwords are filtered out on the device and never sent. A bank message is sent to Flux's server only to be parsed and is not stored; only the transaction the user adds is saved. SMS data is never used for advertising, lending or credit decisions, and never shared or sold. Users can turn SMS reading off in Settings → Privacy at any time, and every feature of Flux works without it.
```
- Video (required, 30–60 s, unlisted YouTube link): open Flux fresh → the "Add bank payments automatically?" screen → Allow → Android prompt → a bank SMS arrives → Flux suggests it → tap Add → show it in Transactions → Settings → Privacy → Read bank SMS off.

---

## 6. Reviewer access (you create this; Flux never creates accounts for you)

1. Make an account in the release app with an email you control, verify it, set the PIN.
2. Add a few expenses, a wallet and a borrow & lend entry so screens aren't empty.
3. Play Console → App access → add: email, password, and this note:
```
Sign in with the email and password above. If asked for an app PIN, it is <PIN>. Flux does not run on rooted devices or emulators built with test-keys; please use a physical device or a Google Play emulator image. Bank SMS reading needs a real bank SMS; the feature can be seen from Settings → Privacy. Flux Pro can be tested with a Play license tester account.
```

---

## 7. Flux Pro subscription

1. Play Console → Monetize → Products → **Subscriptions** → Create: Product ID **`flux_pro`** (must match `PRO_PRODUCT_IDS` on Render).
2. Add two base plans: `monthly` (auto-renewing, 1 month) and `yearly` (auto-renewing, 1 year). Set prices per country
   (suggested start: ₹49/month and ₹399/year in India; Play converts for other countries, and you can adjust).
   Optional: a 7-day free trial offer. Turn on a grace period (7 days).
3. Let the Flux server check purchases:
   - Play Console → Users and permissions → Invite new user → the **Firebase service account email**
     (Firebase → Project settings → Service accounts), with **View financial data** and **Manage orders and subscriptions**.
   - Google Cloud console (same project) → enable **Google Play Android Developer API**.
   - Nothing to paste: the server reuses `FIREBASE_CREDENTIALS_JSON`. (To use a separate account, type its JSON
     into Render → Environment as `GOOGLE_PLAY_CREDENTIALS_JSON`.)
4. Add yourself and testers as **License testers** (Setup → License testing) to buy without being charged.
5. Free allowances: `FREE_SMS_PER_MONTH` and `FREE_SCANS_PER_MONTH` on Render (default 10 each).

---

## 8. Testing tracks

1. Internal testing: upload the `.aab`, add your own email, install from the link, check sign-in (needs the
   SHA fingerprints from section 1), SMS, bill scan, Pro purchase with a license tester.
2. **Closed testing with at least 12 testers for 14 days** (required for new personal developer accounts).
   Ask testers to open the app on several days; Google looks at real use.
3. Apply for production access, answer the questions about the test, then release to production
   (start with a 20% staged rollout).
4. Countries: start with India; add others any time. SMS from Flux's number only goes to countries listed
   in `SMS_COUNTRY_CODES`; everyone else gets "send from your phone".

---

## 9. DLT templates (India, for SMS from Flux's own sender)

Register as **Service Implicit**, header e.g. `FLUXAP`. `{#var#}` is up to 30 characters each.

| Flux template | DLT text |
|---|---|
| lent | `Hi {#var#}, {#var#} has recorded lending {#var#} to you on {#var#}.{#var#} — Sent via Flux` |
| borrowed | `Hi {#var#}, {#var#} has recorded borrowing {#var#} from you on {#var#}.{#var#} — Sent via Flux` |
| settlement | `Hi {#var#}, {#var#} has recorded a repayment of {#var#}. Remaining: {#var#}. — Sent via Flux` |
| reminder_lent | `Hi {#var#}, a friendly reminder: you have {#var#} pending to repay {#var#}{#var#}. — Sent via Flux` |
| reminder_borrowed | `Hi {#var#}, a friendly reminder: {#var#} has {#var#} pending to repay you{#var#}. — Sent via Flux` |

Users can edit their own texts in Settings → SMS Templates. Edited texts won't match DLT and may be
blocked in India; the app warns about this on that screen.

---

## 10. After launch

- Watch Play Console → Android vitals and Crashlytics daily for the first two weeks.
- Reply to reviews; the policy promises replies to privacy requests within 7 days.
- Render Free sleeps after 15 minutes idle (first request then takes about a minute). Move to a paid
  instance before real growth; that's your decision and cost.
