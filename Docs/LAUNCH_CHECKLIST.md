# Flux — Launch Checklist (manual steps)

Everything here needs your accounts, credentials or a decision; it cannot be done in code.
Work top to bottom — earlier items unblock later ones.

## 1. Secrets (do first)

The July audit found these in git history. Treat every value that was ever committed as public.

- [ ] Rotate the **Firebase service-account key** (Firebase console → Project settings → Service accounts → generate new, delete old). Put the JSON in Render as `FIREBASE_CREDENTIALS_JSON`.
- [ ] Rotate the **MongoDB Atlas** user password (Atlas → Database Access) and update `MONGODB_URI` in Render.
- [ ] Generate a fresh `JWT_SECRET_KEY` (`python -c "import secrets; print(secrets.token_urlsafe(64))"`). Rotating it logs everyone out once. The server refuses to start in production without one.
- [ ] Rotate Twilio auth token, Cloudinary API secret and the SMTP (Gmail app) password.

## 2. Backend deploy (Render)

- [ ] In Render: **New → Blueprint**, connect this GitHub repo, pick the branch with the backend (`complete-v1` until it's merged), and set the Blueprint path to `Backend/render.yaml`.
- [ ] Set every `sync: false` env var listed in `Backend/render.yaml` in the Render dashboard.
- [ ] Create Upstash **Redis** and **QStash** in the Upstash console; set `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN`, `QSTASH_TOKEN`, `QSTASH_CURRENT_SIGNING_KEY`, `QSTASH_NEXT_SIGNING_KEY`.
- [ ] Confirm `APP_URL` in `render.yaml` matches the real service URL (QStash signatures are checked against it). If Render gives a different address, also update `API_BASE_URL` in `Mobile/.env`.
- [ ] Deploy, then register the periodic jobs **once**:
  ```
  cd Backend
  $env:QSTASH_TOKEN = "..."; $env:APP_URL = "https://flux-api-4vx2.onrender.com"
  python scripts/register_qstash_schedules.py
  ```
  Verify in the Upstash console that 7 schedules exist, and in Render logs that `POST /internal/tasks/*` return 200 (not 401).
- [ ] Clear the old `000000` placeholder PIN on existing accounts: `python scripts/clear_placeholder_pins.py` (needs `MONGODB_URI` in `Backend/.env`).
- [ ] Check `https://<your-service>/health` returns `{"status":"ok"}`. Indexes and default categories are created when the server starts.
- [ ] Check that rate limits see real client IPs: change your PIN from the app, then find the `audit action=pin.set … ip=…` line in Render logs. It should show your public IP, not a `10.x` address. If it shows a `10.x` address, Render isn't passing `True-Client-IP`/`CF-Connecting-IP` and every user shares one rate-limit bucket (see `Backend/app/core/limiter.py`).
- [ ] **Twilio for India:** carriers block SMS that isn't sent through a DLT-registered sender and template. Register with a DLT operator (Jio, Airtel, Vi or BSNL), then add the sender ID in Twilio. Send a test to a real Indian number before launch. Custom SMS templates from Settings won't match a registered template, so check with Twilio whether they can be delivered; if not, remove that screen.
- [ ] **Email on the Free plan:** Render blocks ports 25, 465 and 587, so Gmail can't work. Create a free [Brevo](https://www.brevo.com) account, verify a sender address, and create an SMTP key. Enter your Brevo SMTP login as `SMTP_USERNAME`, the key as `SMTP_PASSWORD`, and the verified sender as `EMAIL_FROM`. Then sign up from the app and check the code arrives.
- [ ] **Know the Free plan's limits:**
  - The server sleeps after 15 idle minutes, and the first request takes about a minute to wake it. The QStash schedule keeps it awake from 06:30 to 00:30 IST, so this mostly affects night use.
  - You get 750 free hours a month per Render workspace, and this schedule uses about 590. **Don't add another Free service to this workspace:** if the hours run out, Render suspends the API until next month.
  - Move to a paid plan before real users depend on it. Then change `SMTP_PORT` if you like, and run the schedule all night.

## 3. Mobile release build

- [ ] Create `Mobile/.env` from `.env.example`; set `API_BASE_URL`, `PRIVACY_POLICY_URL`, `TERMS_URL`.
- [ ] Generate an upload keystore and `Mobile/android/key.properties` (both are gitignored). **Without it the release build is signed with the debug key and Play rejects it.**
  ```
  keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  ```
- [ ] Set the real AdMob app id: `admobReleaseAppId=ca-app-pub-…~…` in `Mobile/android/local.properties` (release build refuses to run without it).
- [ ] Set `ADMOB_ANDROID_BANNER_ID` / `ADMOB_ANDROID_REWARDED_ID` in Render (ids are in `Docs/AdMob-IDs.txt`).
- [ ] Add the **release** SHA-1 of your upload key (and Play App Signing key) to Firebase → Android app, otherwise Google Sign-In fails in release.
- [ ] **SSL pinning:** after deploying, check who issues your certificate, using your real service address:
  ```
  echo | openssl s_client -connect flux-api-4vx2.onrender.com:443 -servername flux-api-4vx2.onrender.com 2>/dev/null | openssl x509 -noout -issuer -dates
  ```
  The issuer must be Google Trust Services or Let's Encrypt. If it's anyone else, add that root to `Mobile/assets/certs/api_roots.crt` before release. Then run the checks in task S5 of `Docs/FLUTTER_TASKS.md`.
- [ ] `flutter build appbundle --release` and install on a real device; smoke-test login, add expense, offline add + reconnect, PIN lock.

## 4. Play Store

- [ ] Host a **Privacy Policy** and **Terms** page (any public URL) and put the URLs in `Mobile/.env` and the Play listing.
- [ ] **SMS permissions:** the app requests `READ_SMS` / `RECEIVE_SMS` for bank-SMS detection. Play treats these as restricted: fill in the Permissions Declaration Form and expect review scrutiny. If it's rejected, remove the two permissions and the SMS-detection feature. Say in the form that bank SMS text is sent to your server to be read and is not stored.
- [ ] Data safety form: declare email, name, phone, financial info, SMS (bank messages, processed and not stored), contacts' names/phones (borrow/lend and contact import), crash logs, device IDs (FCM/AdMob).
- [ ] Content rating, store listing text, 5+ screenshots, feature graphic.
- [ ] Staged rollout 10% → 50% → 100%.

## 5. After launch

- [ ] When monthly active users approach ~500, add batching to the daily jobs (recipe in `Docs/celery-migration-todo.md`).
- [ ] Watch Crashlytics (now enabled for release builds) and Sentry (`SENTRY_DSN`).
- [ ] Add an alert in Crashlytics for `certificate pin failed`. If it appears, follow the recovery steps in task S5. Render's certificate is next due by 20 Dec 2026, so watch it around then.
