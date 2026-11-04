# Flux — Launch Checklist (manual steps)

Everything here needs your accounts, credentials or a decision; it cannot be done in code.
Work top to bottom — earlier items unblock later ones.

## 1. Secrets (do first)

The July audit found these in git history. Treat every value that was ever committed as public.

- [ ] Rotate the **Firebase service-account key** (Firebase console → Project settings → Service accounts → generate new, delete old). Put the JSON in Render as `FIREBASE_CREDENTIALS_JSON`.
- [ ] Rotate the **MongoDB Atlas** user password (Atlas → Database Access) and update `MONGODB_URI` in Render.
- [ ] Generate fresh `JWT_SECRET_KEY` and `SECRET_KEY` (`python -c "import secrets; print(secrets.token_urlsafe(64))"`). Rotating `JWT_SECRET_KEY` logs everyone out once.
- [ ] Rotate Twilio auth token, Cloudinary API secret and the SMTP (Gmail app) password.

## 2. Backend deploy (Render)

- [ ] Set every `sync: false` env var listed in `Backend/render.yaml` in the Render dashboard.
- [ ] Create Upstash **Redis** and **QStash** in the Upstash console; set `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN`, `QSTASH_TOKEN`, `QSTASH_CURRENT_SIGNING_KEY`, `QSTASH_NEXT_SIGNING_KEY`.
- [ ] Confirm `APP_URL` in `render.yaml` matches the real service URL (QStash signatures are checked against it).
- [ ] Deploy, then register the periodic jobs **once**:
  ```
  cd Backend
  $env:QSTASH_TOKEN = "..."; $env:APP_URL = "https://flux-api.onrender.com"
  python scripts/register_qstash_schedules.py
  ```
  Verify in the Upstash console that 3 schedules exist, and in Render logs that `POST /internal/tasks/*` return 200 (not 401).
- [ ] Clear the old `000000` placeholder PIN on existing accounts: `python scripts/clear_placeholder_pins.py` (needs `MONGODB_URI` in `Backend/.env`).
- [ ] Run `python scripts/create_indexes.py` and `python scripts/seed_categories.py` against production once.
- [ ] Check that rate limits see real client IPs: change your PIN from the app, then find the `audit action=pin.set … ip=…` line in Render logs. It should show your public IP, not a `10.x` address. If it shows a `10.x` address, Render isn't passing `True-Client-IP`/`CF-Connecting-IP` and every user shares one rate-limit bucket (see `Backend/app/core/limiter.py`).
- [ ] Keep the Render plan on **Starter or above** (free tier sleeps and has a 30 s request limit that the daily jobs can hit).

## 3. Mobile release build

- [ ] Create `Mobile/.env` from `.env.example`; set `API_BASE_URL`, `PRIVACY_POLICY_URL`, `TERMS_URL`.
- [ ] Generate an upload keystore and `Mobile/android/key.properties` (both are gitignored). **Without it the release build is signed with the debug key and Play rejects it.**
  ```
  keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  ```
- [ ] Set the real AdMob app id: `admobReleaseAppId=ca-app-pub-…~…` in `Mobile/android/local.properties` (release build refuses to run without it).
- [ ] Set `ADMOB_ANDROID_BANNER_ID` / `ADMOB_ANDROID_REWARDED_ID` in Render (ids are in `Docs/AdMob-IDs.txt`).
- [ ] Add the **release** SHA-1 of your upload key (and Play App Signing key) to Firebase → Android app, otherwise Google Sign-In fails in release.
- [ ] `flutter build appbundle --release` and install on a real device; smoke-test login, add expense, offline add + reconnect, PIN lock.

## 4. Play Store

- [ ] Host a **Privacy Policy** and **Terms** page (any public URL) and put the URLs in `Mobile/.env` and the Play listing.
- [ ] **SMS permissions:** the app requests `READ_SMS` / `RECEIVE_SMS` for bank-SMS detection. Play treats these as restricted: fill in the Permissions Declaration Form and expect review scrutiny. If it's rejected, remove the two permissions and the SMS-detection feature.
- [ ] Data safety form: declare email, name, phone, financial info, contacts' names/phones (borrow/lend), crash logs, device IDs (FCM/AdMob).
- [ ] Content rating, store listing text, 5+ screenshots, feature graphic.
- [ ] Staged rollout 10% → 50% → 100%.

## 5. Decisions only you can make

- [ ] **Home banner ad** — the PRD says "never on Home", but the only banner is on Home (your `home_banner` unit). Keep it or move it to Analytics / Export.
- [ ] **SMS sending** — the app opens the phone's SMS composer (free, user taps Send). Twilio is wired server-side but only sends when the app asks (`send_sms=true`), plus the manual "Send reminder" fallback. Decide whether you want Twilio at all (cost + DLT registration needed for India).
- [ ] **SSL pinning** — skip while on `onrender.com` (cert rotation would break the app). Revisit after moving to a custom domain.

## 6. After launch

- [ ] When monthly active users approach ~500, add batching to the daily jobs (recipe in `Docs/celery-migration-todo.md`).
- [ ] Watch Crashlytics (now enabled for release builds) and Sentry (`SENTRY_DSN`).
