# Flux — privacy, finance and SMS compliance

Checked 15 December 2026 against the laws and Play policies below. This is an engineering
checklist, not legal advice. Have a lawyer read the privacy policy and terms before paid
marketing, or before any country passes about 10,000 users.

Live policy: `https://flux-api-4vx2.onrender.com/privacy` · Terms: `/terms`
(source: `Backend/app/routers/legal.py`, version `POLICY_VERSION`).

Status: ✅ done in the app/server · 🟡 you must do it · ⚪ not applicable now (when it would be)

---

## 1. What Flux handles (record of processing)

GDPR Art. 30 and DPDP both expect you to know this. Keep this table current.

| Data | Why | Legal basis (GDPR) / consent (DPDP) | Where | Kept |
|---|---|---|---|---|
| Name, email, phone, photo, country, currency, time zone | Account | Contract | MongoDB Atlas, Cloudinary | Until account deleted |
| Password hash, PIN hash | Security | Contract | MongoDB | Until deleted |
| Expenses, income, wallets, budgets, subscriptions, notes | The service | Contract | MongoDB | Until deleted |
| Bill photos | Attach bills; reading them on request | Contract | Cloudinary; Google Vision reads text | Until deleted |
| Borrow & lend contacts (name, phone, photo) and entries | Ledger, SMS to them | Contract (user) / legitimate interest (the contact) | MongoDB, Twilio | Until deleted |
| Bank SMS text | Suggest a transaction | **Consent** (dialog + Android permission) | Sent to server, parsed in memory, **never stored** | Not kept |
| Statement files and their passwords | Import | Contract | Parsed in memory, **never stored** | Not kept |
| Phone contacts | Pick people to add | **Consent** (permission) | Only picked entries are sent | Until deleted |
| Crash reports, usage analytics | Fix bugs, improve | **Consent** (Settings → Privacy; analytics off by default in EU/EEA/UK/CH) | Firebase | Google's defaults (90 days crash, 14 months analytics) |
| Push token | Notifications | Contract | MongoDB, Firebase | Until logout/deletion |
| Flux Pro purchase token, plan, renewal date | Pro | Contract | MongoDB; Google Play | Until deleted |
| Security log (action, time, IP) | Detect misuse | Legal obligation (DPDP Rule 6) / legitimate interest | MongoDB `audit_logs`, TTL 1 year | 1 year, also after deletion |
| Consent record (`terms_accepted_at`, `terms_version`) | Prove consent | Legal obligation | MongoDB | Until deleted |

Not collected: location, advertising ID (removed from the manifest), card numbers, bank logins,
call logs, contacts you don't pick, SMS from personal numbers, OTPs.

---

## 2. India

### DPDP Act 2023 + DPDP Rules 2025
The Rules were notified in November 2025; most duties apply from **May 2027**. Flux already does them:

| Duty | Status |
|---|---|
| Itemised notice in clear language, before consent | ✅ privacy policy sections "What Flux collects and why", "Bank SMS" |
| Consent by a clear action, not a notice | ✅ sign-up checkbox (18+ and Terms/Privacy), recorded with version and time; Google sign-in shows the same text |
| Separate consent for SMS reading | ✅ in-app dialog before Android's prompt |
| Withdraw as easily as given | ✅ Settings → Privacy (Read bank SMS, Crash reports, Usage analytics); turning SMS off also stops the background listener |
| Rights: access, correction, erasure | ✅ Export data, edit, Delete account (immediate) |
| Right to nominate | ✅ by email (policy) |
| Grievance redressal | ✅ contact in policy; reply 7 days, resolve 30 days. 🟡 Answer emails within that time |
| Children (under 18) | ✅ 18+ only, stated at sign-up and in Terms |
| Security safeguards | ✅ HTTPS + certificate pinning, hashed passwords/PINs, encrypted on-phone storage, screenshot block, root check, rate limits, audit log |
| Keep security logs 1 year | ✅ `audit_logs` TTL = 1 year |
| Breach: tell the Board and each affected user without delay, details within 72 h | 🟡 Follow section 6 below |
| Data Protection Board complaints | ✅ mentioned in policy |
| Significant Data Fiduciary duties (DPO, audits, DPIA) | ⚪ only if the government names Flux as one |

### IT Act 2000, s.43A + SPDI Rules 2011 (until DPDP fully replaces them)
Financial information is "sensitive personal data". ✅ Privacy policy published, consent taken,
reasonable security practices in place. 🟡 If you form a company, the Rules expect a documented
security programme (ISO 27001 or similar). This document plus `Docs/BACKEND_AUDIT.md` is a start.

### RBI
⚪ Flux doesn't hold, move or lend money and doesn't pull bank data. Digital Lending Directions,
PPI and Account Aggregator rules don't apply. They would if you add loans, a wallet, or bank-account linking.

### TRAI (TCCCPR 2018, DLT) — SMS sent by Flux to Indian numbers
🟡 Required before Flux can text Indian numbers from its own sender:
1. Register as a Principal Entity on a DLT portal (Jio, Airtel, Vi or BSNL; about ₹5,900 once).
2. Register a 6-letter header (sender ID), e.g. `FLUXAP`, as **Service Implicit**.
3. Register each SMS text as a template. Copy them from `Docs/PLAY_STORE.md` → "DLT templates".
   Any link in a template must be whitelisted (TRAI URL whitelisting, since October 2024).
4. Give Twilio the Entity ID, header and template IDs, create a Messaging Service with the
   header, then type its SID into Render → Environment as `TWILIO_MESSAGING_SERVICE_SID`.
5. Add `91` to `SMS_COUNTRY_CODES` on Render.

Until then, set `SMS_COUNTRY_CODES` on Render to a country you have registered (or `none`), and
the app offers to send each message from the user's own phone. People are still told, and
it costs nothing.

### Consumer protection: Central Consumer Protection Authority (CCPA India) dark-pattern guidelines 2023
✅ Flux Pro: price and renewal shown before buying, "Not now" on every prompt, no false urgency or
countdowns, no hidden costs, cancel in one tap (Manage in Google Play), all features stay usable free.

---

## 3. European Union / EEA, UK, Switzerland (GDPR, UK GDPR, ePrivacy/PECR)

| Duty | Status |
|---|---|
| Lawful basis per purpose | ✅ section 1 and policy "Legal bases" |
| Consent for non-essential tracking (ePrivacy) | ✅ analytics off by default when the phone's region is EU/EEA/UK/CH; crash reports can be turned off |
| Rights: access, rectification, erasure, restriction, objection, portability, complaint | ✅ policy "Your rights"; export gives CSV/Excel/PDF |
| International transfers | ✅ policy names processors and SCCs. 🟡 Accept each provider's DPA (MongoDB, Render, Upstash, Cloudinary, Google/Firebase, Twilio, Brevo, Sentry) in their dashboards; most apply automatically with their terms |
| Breach notice to the authority within 72 h | 🟡 section 6 |
| EU/UK representative (Art. 27) | 🟡 Needed once you actively target EU/UK users (marketing, EU store listing at scale). Not needed while use there is occasional |
| DPIA | ⚪ Not required at this size; do one if you add bank-account linking or credit scoring |
| SMS marketing rules (PECR) | ⚪ Flux sends no marketing SMS; ledger messages are sent at the user's request |

---

## 4. United States

| Law | Status |
|---|---|
| **CCPA/CPRA (California)** | ⚪ Legally applies only above $26.6M revenue, 100,000 Californians' data, or 50% of revenue from selling data. ✅ The policy already gives the notice at collection, categories, rights, "no sale or sharing", and the sensitive-information limit, so nothing changes if you cross it |
| Other state privacy laws (VA, CO, CT, TX, OR…) | ⚪ Similar thresholds; same notice covers them |
| GLBA / FTC Safeguards Rule | ⚪ Flux doesn't connect to bank accounts or offer financial products. Revisit if you add Plaid-style bank linking |
| TCPA / CTIA / A2P 10DLC (texts to US numbers) | 🟡 Twilio blocks unregistered US traffic. Register a 10DLC brand and campaign (or toll-free verification) before adding `1` to `SMS_COUNTRY_CODES`. Until then US contacts get the text from the user's own phone, which carries no TCPA risk for you |
| COPPA | ✅ 18+ only |

---

## 5. Google Play policies

| Policy | Status |
|---|---|
| SMS permissions (READ_SMS, RECEIVE_SMS) | ✅ Core feature with prominent disclosure before the prompt; never used for lending/credit; OTPs and personal SMS skipped. 🟡 Fill the Permissions Declaration with the text in `PLAY_STORE.md` and upload the demo video |
| User Data: prominent disclosure and consent | ✅ dialog text says what, why, and that it's not shared or used for ads/lending |
| Data safety form | 🟡 Answers in `PLAY_STORE.md` |
| Account deletion (in app + web link) | ✅ Settings → Delete account; `/privacy#delete-account` |
| Financial features declaration | 🟡 "Personal finance / money management"; no loans, no crypto, no trading |
| Payments: Play Billing for digital goods | ✅ Flux Pro uses Google Play Billing; server checks every purchase with Google |
| Subscriptions: clear terms, easy cancel | ✅ Pro screen text and "Manage or cancel in Google Play" |
| Advertising ID | ✅ AD_ID permissions removed; ads declaration: **No ads** |
| Target API level | ✅ Flutter targets SDK 36 |
| Families | ✅ Target audience 18+ |

---

## 6. If there's a data breach

1. Contain it: rotate the leaked secret on Render (JWT key, Mongo password, Twilio, etc.) and redeploy.
2. Work out what and whose data was affected (MongoDB Atlas access logs, Render logs, `audit_logs`).
3. **India**: tell the Data Protection Board and each affected user without delay; send the Board
   the full report within 72 hours (what happened, data, users, steps taken).
4. **EU/UK**: tell the supervisory authority within 72 hours if there's a risk to people, and the
   users directly if the risk is high.
5. **US states**: notify residents as each state's breach law requires (usually "without unreasonable delay").
6. Write down what happened and what changed, even if nobody needed to be told.

---

## 7. Your to-do list (only you can do these)

- [ ] Choose a support email you read, set as `EMAIL_FROM` on Render; it's the grievance contact.
- [ ] Accept the DPAs in each provider's dashboard (section 3).
- [ ] DLT registration (India) and 10DLC (US) before turning server SMS on for those countries.
- [ ] Play Console forms (SMS declaration, Data safety, Financial features, Ads = No, Target audience 18+).
- [ ] Re-read the privacy policy whenever you add a new service or data type, change `POLICY_VERSION`
      in `legal.py`, and say so in the app.
