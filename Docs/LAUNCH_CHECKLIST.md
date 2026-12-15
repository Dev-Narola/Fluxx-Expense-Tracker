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
- [ ] Periodic jobs register themselves: on every start the server posts the 7 QStash schedules (safe to repeat). Check the Render log for `QStash schedules registered: 7`, then that `POST /internal/tasks/*` return 200 (not 401). `scripts/register_qstash_schedules.py` does the same by hand if you need it.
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

- [ ] Create `Mobile/.env` from `.env.example`. `API_BASE_URL` is the Render address; the privacy policy and terms are served by the same server at `/privacy` and `/terms`.
- [ ] Generate a keystore and `Mobile/android/key.properties` (both are gitignored). **Back the keystore up and keep it forever:** Android only installs an update signed with the same key, so losing it means everyone has to uninstall and reinstall.
  ```
  keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  ```
- [ ] Add the **release** SHA-1 of that keystore to Firebase → Android app, otherwise Google Sign-In fails in the release build.
- [ ] **SSL pinning:** after deploying, check who issues your certificate, using your real service address:
  ```
  echo | openssl s_client -connect flux-api-4vx2.onrender.com:443 -servername flux-api-4vx2.onrender.com 2>/dev/null | openssl x509 -noout -issuer -dates
  ```
  The issuer must be Google Trust Services or Let's Encrypt. If it's anyone else, add that root to `Mobile/assets/certs/api_roots.crt` before release. Then run the checks in task S5 of `Docs/FLUTTER_TASKS.md`.
- [ ] There is one build, with bank SMS detection:
  - APK to share: `flutter build apk --release` → `Mobile/build/app/outputs/flutter-apk/app-release.apk`.
  - Google Play: `flutter build appbundle --release` → `Mobile/build/app/outputs/bundle/release/app-release.aab`.
- [ ] Install the APK on a real phone and go through task T2 in `Docs/FLUTTER_TASKS.md`.

## 4. Sharing with friends and family

Until it's on the Play Store, Flux is shared as an APK file. It has no ads.

- [ ] Send `Mobile/build/app/outputs/flutter-apk/app-release.apk` privately (WhatsApp, Drive, email).
- [ ] On each phone, allow "Install unknown apps" for the app the file was opened from, then install.
- [ ] Because Flux reads bank SMS, Play Protect in India may block installing it from WhatsApp, Drive or a browser. If that happens: Play Store → profile picture → Play Protect → settings (gear) → turn off "Scan apps with Play Protect", install Flux, then turn scanning back on. Installing from the Play Store (section 4b) avoids this.
- [ ] For an update, build again with the **same keystore** and send the new APK; it installs over the old one and keeps the user signed in.
- [ ] Tell people Flux won't open on a rooted phone, and to add their phone number in Profile so friends can link a shared borrow & lend ledger with them.

## 4b. Google Play

Everything for Play Console (listing text, Data safety answers, SMS declaration, reviewer note,
Flux Pro subscription, DLT templates) is in `Docs/PLAY_STORE.md`, with the icon and feature graphic in
`Docs/play_assets/`. What each privacy and SMS law needs is in `Docs/COMPLIANCE.md`.

Server settings on Render → Environment (non-secret, defaults shown):
- `SMS_COUNTRY_CODES` (empty = any country). Calling codes Flux may text from its own number, e.g. `91,1`.
  Until DLT (India) or 10DLC (US) is done, set it to `none` so the app offers "send from your phone" straight away.
- `TWILIO_MESSAGING_SERVICE_SID`: after DLT approval (type it in yourself).
- `FREE_SMS_PER_MONTH=10`, `FREE_SCANS_PER_MONTH=10`, `PRO_PRODUCT_IDS=flux_pro`.

- [ ] Create a Play Console developer account (one-time US$25; Google verifies your identity).
- [ ] New personal accounts must run a **closed test with at least 12 testers for 14 days** before going public. Friends and family can be those testers; they install from the Play Store link, with no Play Protect warning.
- [ ] Upload `app-release.aab`. Privacy policy URL: `https://flux-api-4vx2.onrender.com/privacy`. Account deletion URL: `https://flux-api-4vx2.onrender.com/privacy#delete-account`.
- [ ] Fill in the **SMS permissions declaration**: choose "SMS-based money management" and explain that Flux reads bank SMS to suggest transactions. Google decides case by case. If it's refused, remove RECEIVE_SMS and READ_SMS from `Mobile/android/app/src/main/AndroidManifest.xml` for the Play build.
- [ ] Data safety form: personal info (name, email, phone), financial info (transactions you enter), photos (bills, profile), contacts (only the ones picked), app activity and crash logs. Data is encrypted in transit and can be deleted from Settings.

## 5. After launch

- [ ] When monthly active users approach ~500, add batching to the daily jobs (recipe in `Docs/celery-migration-todo.md`).
- [ ] Watch Crashlytics (now enabled for release builds) and Sentry (`SENTRY_DSN`).
- [ ] Add an alert in Crashlytics for `certificate pin failed`. If it appears, follow the recovery steps in task S5. Render's certificate is next due by 20 Dec 2026, so watch it around then.
