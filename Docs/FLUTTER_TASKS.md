# Flux: Flutter Task List

**Status, 15 Nov 2026:** every task in Parts A to S, L and T1 is done in code, and `flutter analyze` and `flutter test` pass. AdMob was removed from the app and the backend (the app is shared privately, with no ads), which also covers A5. The Home cards from G1 (budget bar, top categories, owed/owe) were later removed from Home on request. **Left: T2**, the check on a real phone, and running `integration_test/smoke_test.dart` on a phone.

The backend for all of this is done and tested. Each task below is app work only.

Do **Part A first**: the app doesn't work with the new backend until those are in. After that, the order is up to you.

Each task says which files to change, what to do, and how to know it's done. All paths start at `Mobile/lib/`.

## Saving memory while you work

- Check one file at a time: `flutter analyze lib/app/modules/auth`
- Run one test at a time: `flutter test test/app_lock_guard_test.dart`
- Test on a real phone over USB, not an emulator.
- Build for your phone only: `flutter build apk --debug --target-platform android-arm64`
- If Gradle runs out of memory, set `org.gradle.jvmargs=-Xmx2g` in `android/gradle.properties`.

---

## Part A: do these first

### A1. Send auth details in the request body
**File:** `app/core/network/auth_api_service.dart`

The backend no longer reads these from the URL. Change `queryParameters:` to `data:` in three calls:

```dart
// verifyEmail
await dio.post('/v1/auth/verify-email', data: {'email': email, 'otp': otp});
// resendOtp
await dio.post('/v1/auth/resend-otp', data: {'email': email});
// forgotPassword
await dio.post('/v1/auth/forgot-password', data: {'email': email});
```

**Done when:** you can register, get the code by email, and verify.

### A2. Make Change PIN update the server
**Files:** `repository/auth_repository.dart`, `app/modules/change_pin/controllers/change_pin_controller.dart`

Right now Change PIN only saves on the phone, so the server keeps the old PIN and Wallet Adjust rejects the new one.

1. In `auth_repository.dart`, change `setupPin` to take the current PIN:
   ```dart
   Future<void> setupPin(String pin, {String? currentPin}) async {
     await dio.post('/v1/auth/setup-pin', data: {'pin': pin, 'current_pin': ?currentPin});
   }
   ```
2. In `change_pin_controller.dart`, save the PIN in a field when `_verifyCurrentPin` passes. In `_confirmAndSave`, call `setupPin(newPin, currentPin: savedPin)` first, and only call `securityService.savePin` if it succeeds.

**Done when:** after changing your PIN, Wallet Adjust accepts the new PIN and refuses the old one.

### A3. Send SMS through Twilio, not the phone's SMS app
**File:** `app/modules/borrow_lend/controllers/borrow_lend_controller.dart`

1. In `addEntry` (line ~153) pass `sendSms: sendSms` to the repository and remove the `_handleNativeSms` call.
2. In `settleEntry` (line ~182) do the same.
3. In `sendReminder` (line ~221) call the repository's send-reminder method for `POST /v1/ledger/{id}/sms`. A 502 means the SMS failed, so show the error.
4. Delete `_handleNativeSms` (line ~237).

The Send SMS switch on the Add Entry screen still works: off means no SMS for that entry.

**Done when:** adding an entry doesn't open the SMS app, and the entry's SMS log shows `sent` (or `failed` if Twilio isn't set up yet).

### A4. Save exports to the phone and open the share sheet
**File:** `app/modules/export/controllers/export_controller.dart`

Exports now come back as a file instead of being emailed. Replace the `dio.post` and the "will be emailed" snackbar in `export()`:

```dart
final response = await dio.post<List<int>>(
  '/v1/export/transactions',
  data: {
    'start_date': DateFormat('yyyy-MM-dd').format(startDate.value),
    'end_date': DateFormat('yyyy-MM-dd').format(endDate.value),
    'format': formatStr,
    'filter': filter,
    if (selectedCategoryIds.isNotEmpty) 'category_ids': selectedCategoryIds.toList(),
  },
  options: Options(responseType: ResponseType.bytes),
);
final name = RegExp(r'filename="(.+)"')
    .firstMatch(response.headers.value('content-disposition') ?? '')
    ?.group(1) ?? 'flux_export.$formatStr';
final dir = await getApplicationDocumentsDirectory();
final file = File('${dir.path}/$name');
await file.writeAsBytes(response.data!);
await Share.shareXFiles([XFile(file.path)]);
```

`selectedCategoryIds` comes from task H1. Use an empty list until then.

Android 10 and later block apps from writing straight into Downloads without extra platform code. This saves in the app's own folder and opens the share sheet, where the user can save the file wherever they like. If you want it in Downloads automatically, add a MediaStore package such as `media_store_plus`.

**Done when:** an Excel export opens the share sheet, and the file has 4 sheets.

### A5. Remove the Home banner ad
**File:** `app/modules/dashboard/views/widgets/home_content_view.dart`

Delete `const AdaptiveBannerAd(),` at line 126 and its import. Keep `adaptive_banner_ad.dart`, since the PRD puts banners on Analytics, Export and Expense History.

**Done when:** Home shows no ad.

### A6. Fix the ADD button on a detected bank SMS
**Files:** `app/modules/dashboard/controllers/dashboard_controller.dart`, `app/modules/transactions/controllers/add_transaction_controller.dart`

The form treats any Map as "edit this expense", so ADD opens edit mode with no expense ID.

1. In `add_transaction_controller.dart` (line ~63), check for a `prefill` key before the edit check:
   ```dart
   if (args is Map && args['prefill'] == true) {
     amountController.text = '${args['amount'] ?? ''}';
     titleController.text = args['title'] ?? '';
     // also set category, payment method and date when present
     smsExternalId = args['external_id'];
     return;
   }
   ```
2. In `dashboard_controller.dart`, pass `{'prefill': true, 'amount': ..., 'title': ..., ...}`. Task K2 fills in the rest.
3. When saving, add `'external_id': smsExternalId` to the expense data if it's set. The server answers 409 if that SMS was already added.

Use your controller's real field names.

**Done when:** ADD opens a new expense with the amount filled in, and saving creates one expense.

### A7. Give the server time to wake up
**File:** `app/bindings/app_binding.dart` lines 23 and 24

The backend is on Render's Free plan, which sleeps when idle and takes about a minute to wake. With today's 30-second limits, the first request after a quiet spell fails. Change both to 90 seconds:

```dart
connectTimeout: const Duration(seconds: 90),
receiveTimeout: const Duration(seconds: 90),
```

**Done when:** opening the app in the middle of the night, after it's been idle, loads slowly but doesn't show an error.

### A8. Point the app at the live server
**Files:** `Mobile/.env`, `Mobile/.env.example` line 1, `app/bindings/app_binding.dart` line 16

Render gave the server the address `https://flux-api-4vx2.onrender.com`, because `flux-api` was already taken. The old `flux-api.onrender.com` isn't ours, so anything the app sends there, including passwords, wouldn't reach our server. Replace it with the new address in all three places.

**Done when:** searching `Mobile/` for `flux-api.onrender.com` finds nothing, and the app can reach the live server.

---

## Part B: Login and app lock

### B1. Add a biometric step to onboarding
**Files:** `app/modules/auth/controllers/auth_controller.dart`, new view in `app/modules/auth/views/`, `app/routes/`

After the PIN is saved (`auth_controller.dart` line ~331), go to a new screen before `BALANCE_SETUP`. It offers **Enable fingerprint** and **Skip**. Enable calls `securityService.authenticateWithBiometric()`, then `setBiometric(true)` if that succeeds. Skip the screen when `refreshBiometricAvailability()` returns false.

**Done when:** a new user sees the step on a phone with a fingerprint sensor, and doesn't on one without.

### B2. Enforce the PIN lockout
**File:** `app/modules/app_lock/controllers/app_lock_controller.dart`

The server now counts wrong PINs: 5 wrong gives a 30-second wait, and 3 rounds of that locks the PIN.

In `_verifyPin`, when online, call `authRepository.verifyPin(pin)` and handle:

| Status | Meaning | Do |
|---|---|---|
| 200 | Right PIN | Save it locally with `savePin`, then unlock |
| 401 | Wrong | Show the server's `detail`, which says how many tries are left |
| 429 | Cooldown | Start `_startLockoutTimer` using the `Retry-After` header |
| 423 | Locked | Show "PIN locked" and only the Forgot PIN option (B3) |

When offline, keep checking locally, and count the rounds locally too. Save the count in the security box so restarting the app doesn't reset it.

Also read `pin_locked` from `GET /v1/auth/me` on app start.

**Done when:** 15 wrong PINs lock the app, and restarting it doesn't unlock it.

### B3. Reset a forgotten PIN by email
**Files:** `app/modules/app_lock/controllers/app_lock_controller.dart`, `app/modules/app_lock/views/app_lock_view.dart`, `repository/auth_repository.dart`

`forgotPin()` currently signs the user out. Replace it with:
1. `POST /v1/auth/forgot-pin` (no body) emails a 6-digit code.
2. Ask for the code and a new PIN.
3. `POST /v1/auth/reset-pin` with `{"otp": "...", "pin": "..."}`.
4. On success call `securityService.savePin(newPin)` and unlock.

Keep sign-out as the fallback when there's no connection.

**Done when:** a locked PIN can be reset with the emailed code without signing out.

### B4. Let the user choose the auto-lock time, and lock on inactivity
**Files:** `app/core/services/app_lock_guard.dart`, `app/core/services/security_service.dart`, `app/modules/settings/views/settings_view.dart`, `main.dart`

1. Save an `autoLockMinutes` setting in `SecurityService` (default 1).
2. Add **Auto-lock after** to Settings → Security with 1, 5 and 15 minutes.
3. In `AppLockGuard`, use that value instead of the fixed `relockAfter`, and keep the `shouldRelock` test passing by passing the duration in.
4. Add a `lastTouch` time to the guard, plus a timer that checks every 15 seconds and locks when idle too long.
5. In `main.dart`, wrap the app with `GetMaterialApp(builder: (context, child) => Listener(onPointerDown: (_) => AppLockGuard.to.touch(), child: child))`.

**Done when:** the app locks after the chosen time, both in the background and when left open untouched.

### B5. Salt the PIN stored on the phone
**File:** `app/core/services/security_service.dart`

An unsalted SHA-256 of a 4-digit PIN can be reversed instantly. Replace `_hashPin` and `verifyPin`:

```dart
String _hashPin(String pin, List<int> salt) {
  final hmac = Hmac(sha256, salt);
  List<int> digest = utf8.encode(pin);
  for (var i = 0; i < 100000; i++) {
    digest = hmac.convert(digest).bytes;
  }
  return base64Encode(digest);
}

Future<void> savePin(String pin) async {
  final random = Random.secure();
  final salt = List<int>.generate(16, (_) => random.nextInt(256));
  await _box.put(_pinHashKey, 'v2:${base64Encode(salt)}:${_hashPin(pin, salt)}');
  // keep the existing _pinLengthKey and _hasPinKey lines
}

Future<bool> verifyPin(String pin) async {
  final stored = _box.get(_pinHashKey) as String?;
  if (stored == null) return false;
  if (!stored.startsWith('v2:')) {
    // Older install: check the old hash, then upgrade it.
    final ok = stored == sha256.convert(utf8.encode(pin)).toString();
    if (ok) await savePin(pin);
    return ok;
  }
  final parts = stored.split(':');
  return parts[2] == _hashPin(pin, base64Decode(parts[1]));
}
```

**Done when:** an existing PIN still works after updating the app, and the stored value starts with `v2:`.

### B6. Show why a new password was refused
**Files:** `app/modules/account/controllers/account_controller.dart`, `app/modules/auth/controllers/auth_controller.dart`

The server now rejects any of the last 3 passwords with a 400. Show the response's `detail` in the snackbar rather than a generic error.

**Done when:** reusing your current password shows "New password must be different from your last 3 passwords."

---

## Part C: Wallet and income

### C1. Low-balance limit setting
**Files:** `app/modules/settings/views/settings_view.dart`, `app/modules/settings/controllers/settings_controller.dart`, `app/modules/wallets/controllers/wallets_controller.dart`

1. Add **Low balance alert** to Settings → Wallet. Show `low_balance_threshold` from `GET /v1/auth/me`, and save with `PUT /v1/auth/update-profile` `{"low_balance_threshold": 1000}`.
2. Delete `_triggerLowBalanceAlert`, its notification setup and the hard-coded threshold from `wallets_controller.dart`. The server now sends this push, once a day at most.

**Done when:** spending below your limit sends one push, and a second expense the same day doesn't send another.

### C2. Red balance and count-up on Home
**Files:** `app/modules/dashboard/views/widgets/home_content_view.dart`, `app/modules/dashboard/views/widgets/total_liquidity_section.dart`

1. Add `isLow` to `TotalLiquiditySection`, taken from `is_low_balance` in `GET /v1/analytics/home` (see G1). Show the balance in `AppColors.error` when true.
2. Wrap the balance text in `TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: balance), duration: Duration(milliseconds: 800), builder: ...)`.

**Done when:** the balance counts up on opening and turns red below your limit.

### C3. Recurring salary
**Files:** `app/modules/wallets/views/add_income_view.dart`, `app/modules/wallets/controllers/wallets_controller.dart`

Add a **Repeats monthly** switch and a day-of-month picker (1 to 31). Send `is_recurring: true` and `recurrence_day: 25` with `POST /v1/income/`. Days past the end of a short month are handled by the server.

To show or stop them: `GET /v1/income/?recurring=true`, and `PUT /v1/income/{id}` with `{"is_recurring": false}`.

**Done when:** saving shows a `next_date` on the right day, and the income appears automatically on that day.

### C4. Edit every income field
**Files:** `app/modules/wallets/views/wallets_view.dart`, `app/modules/wallets/views/add_income_view.dart`

Change **Edit amount** in `_showIncomeActions` to **Edit**. Load with `GET /v1/income/{id}`, open `add_income_view` filled in, and save with `PUT /v1/income/{id}`. Any of `title, amount, source, date, note, transaction_type, is_recurring, recurrence_day` can be sent.

**Done when:** changing title, date or source saves, and the wallet entry updates.

---

## Part D: Expenses

### D1. Recently Deleted screen
**Files:** new `app/modules/transactions/views/recently_deleted_view.dart`, `app/routes/`, `app/modules/settings/views/settings_view.dart`

List from `GET /v1/expenses/deleted` (already in `expense_category_api_service.dart`). Add a **Restore** button that calls `POST /v1/expenses/{id}/restore`, then refreshes the wallet. Link it from Settings → Data. Note on screen that items are removed permanently after 30 days.

**Done when:** a deleted expense can be restored and the balance goes back down.

### D2. Filters and sort on the transactions list
**Files:** `app/core/network/wallet_api_service.dart`, `repository/wallets_repository.dart`, `app/modules/transactions/controllers/transactions_controller.dart`, `app/modules/transactions/views/transactions_view.dart`

The list uses `GET /v1/wallet/transactions`, which now accepts:

| Param | Example |
|---|---|
| `type` | `credit` or `debit` |
| `start_date`, `end_date` | ISO dates |
| `category_id` | a category id |
| `payment_method` | `cash`, `upi`, `card`, `netbanking`, `other` |
| `min_amount`, `max_amount` | numbers |
| `search` | text in the description |
| `sort` | `-date` (default), `date`, `-amount`, `amount` |

1. Add these parameters to `getTransactions`.
2. Add a filter sheet to the list screen.
3. Replace `_filterExpenses` with a server call. Debounce the search box by about 400 ms.

Category and payment filters only return expenses, because income doesn't have them.

**Done when:** each filter and sort changes the list, including rows that weren't loaded yet.

### D3. Infinite scroll
**File:** `app/modules/transactions/views/transactions_view.dart`

Delete `_LoadMoreButton`. Add a `ScrollController` that calls `fetchExpenses(reset: false)` when `position.pixels > position.maxScrollExtent - 300`. Add a `hasMore` flag to the controller, set false when a page returns fewer than 20 rows, so it stops asking.

**Done when:** scrolling loads more rows with no button, and stops at the end.

### D4. Recurring expenses: choose a cycle, then pause or cancel
**Files:** `app/modules/transactions/views/add_transaction_view.dart`, `app/modules/transactions/controllers/transactions_controller.dart`, new `recurring_expenses_view.dart`, `app/routes/`

1. Next to the recurring switch, add a picker for daily, weekly, monthly and yearly. Send `'recurrence': {'cycle': 'weekly'}` with `is_recurring`.
2. New screen from `GET /v1/expenses/recurring`, linked from Settings:
   - Pause or resume: `PATCH /v1/expenses/{id}/recurrence` `{"is_active": false}`
   - Cancel: `DELETE /v1/expenses/{id}/recurrence`

**Done when:** a paused expense isn't added on its date, and a cancelled one disappears from the list.

### D5. Show edit history
**File:** `app/modules/transactions/views/transaction_detail_view.dart`

Add a **History** section from `expense['history']`. Each item has `changed_at, changed_field, old_value, new_value`. Example line: "Amount changed from ₹100 to ₹150 on 5 Nov".

**Done when:** editing an amount adds a line.

### D6. Full-screen pinch-zoom on bill photos
**File:** `app/modules/transactions/views/transaction_detail_view.dart`

Make the bill image at line ~360 tappable. Open a black full-screen page with `InteractiveViewer(minScale: 1, maxScale: 5, child: Image.network(url))`.

**Done when:** tapping the bill opens it full screen and you can pinch to zoom.

The 800 KB limit is now enforced on the server, so no app change is needed for that.

---

## Part E: Subscriptions

### E1. Trial option
**Files:** `app/modules/subscriptions/views/add_subscription_view.dart`, `app/modules/subscriptions/controllers/add_subscription_controller.dart`

Add a **Free trial** switch and a trial end date. Send `is_trial: true` and `trial_end_date`. The first charge happens on that date. Show `status: "trial"` on the list and detail screens.

**Done when:** a trial shows its end date, and alerts arrive 3 and 1 days before it and on the day.

### E2. Custom reminder days
**File:** `app/modules/subscriptions/controllers/add_subscription_controller.dart` line ~151, and its view

Replace `'reminder_days': [3, 1]` with values from selectable chips: 14, 7, 3, 1, defaulting to 7, 3, 1. Also delete `'status': 'active'`, which the server ignores.

**Done when:** a subscription with 7 selected sends a reminder 7 days before billing.

### E3. Due this week, yearly total, most expensive
**File:** `app/modules/subscriptions/views/subscriptions_view.dart`

Use `GET /v1/subscriptions/summary`, which now returns:
```json
{
  "monthly_burn": 1801.0,
  "annual_projection": 21612.0,
  "active_count": 4,
  "most_expensive": {"id": "...", "name": "Gym", "amount": 1000.0, "cycle": "monthly", "monthly_cost": 1000.0},
  "due_this_week": [ ...subscriptions... ]
}
```
Add a **Due this week** section at the top, the yearly total beside the monthly one, and a highlight card for the most expensive. `most_expensive` is null when there are none.

**Done when:** all three show, and nothing breaks with zero subscriptions.

---

## Part F: Borrow and lend

### F1. "Add to wallet" on borrow entries
**Files:** `app/modules/borrow_lend/views/add_entry_view.dart`, `app/modules/borrow_lend/controllers/add_entry_controller.dart`

Show an **Add to wallet** switch only when the direction is Borrowed, off by default. Send `add_to_wallet: true`. Repaying such an entry takes the money out of the wallet again.

**Done when:** borrowing ₹500 with it on raises the balance by ₹500, and with it off leaves the balance alone.

### F2. Per-contact auto-SMS switch
**Files:** `app/modules/borrow_lend/views/contact_profile_view.dart`, `app/core/network/borrow_lend_api_service.dart`

Add an **Auto-send SMS** switch from `contact['auto_sms']`. Save with `PUT /v1/contacts/{id}` as a form field `auto_sms=true` or `false`.

**Done when:** with it off, new entries for that contact send no SMS.

### F3. Custom SMS templates
**Files:** new `app/modules/settings/views/sms_templates_view.dart`, `app/routes/`, Settings link

- `GET /v1/ledger/sms-templates` returns `templates`, `defaults` and `placeholders`.
- `PUT /v1/ledger/sms-templates` with `{"templates": {"lent": "Hi {contact}, I lent you ₹{amount}. {user}"}}`.
- Sending an empty text resets that one to its default.

The kinds are `lent`, `borrowed`, `settlement`, `reminder_lent` and `reminder_borrowed`. The placeholders are `contact, user, amount, remaining, date, reason, due`. A 422 means an unknown placeholder or over 300 characters, so show `detail`.

**Check first:** Indian carriers block SMS that doesn't match a DLT-registered template. Confirm with Twilio that custom text will be delivered before spending time on this screen.

**Done when:** an edited template is what the contact receives.

### F4. Import contacts from the phone
**Files:** `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, `app/modules/borrow_lend/views/`, `app/core/network/borrow_lend_api_service.dart`

1. Add `flutter_contacts` and the `READ_CONTACTS` permission.
2. Add **Import from phone**: ask permission, show a multi-select list.
3. `POST /v1/contacts/import` with `{"contacts": [{"name": "Meera", "phone": "+91 98765 11111"}]}`, up to 500 at a time.
4. Show the result from `created`, `skipped_invalid` and `skipped_duplicate`.

Send only the contacts the user picked.

**Done when:** picked contacts appear, and importing them again adds none.

### F5. SMS log for each entry
**File:** `app/modules/borrow_lend/views/contact_ledger_view.dart`

`GET /v1/contacts/{id}/ledger` already returns `sms_log` on every entry, with `sent_at, status, type, message_preview`. Replace `_SmsLogCard` (line ~823) with a per-entry list or bottom sheet. Show `failed` in red with a **Retry** button that calls `POST /v1/ledger/{id}/sms`.

**Done when:** each entry shows its own messages and their status.

### F6. Edit a ledger entry
**Files:** `app/modules/borrow_lend/views/contact_ledger_view.dart`, reuse `add_entry_view.dart`

`updateEntry` already exists in the API service. Add **Edit** to an entry's menu, and send any of `amount, date, due_date, reason` to `PUT /v1/ledger/{id}`. A 422 means the amount is below what's already settled, so show `detail`.

**Done when:** changing an amount corrects the contact's balance and the wallet.

---

## Part G: Home and analytics

### G1. Home: budget bar, top-3 donut, borrow/lend summary
**Files:** `app/core/network/analytics_api_service.dart`, `app/modules/dashboard/views/widgets/home_content_view.dart`, new widgets

`GET /v1/analytics/home` returns everything in one call:
```json
{
  "balance": 8897.0,
  "low_balance_threshold": 500.0,
  "is_low_balance": false,
  "income_this_month": 60000.0,
  "spent_this_month": 1100.0,
  "budget": {"total_budget": 1000.0, "spent": 500.0, "percentage": 50.0, "has_budgets": true},
  "subscription_monthly_burn": 100.0,
  "ledger": {"you_are_owed": 700.0, "you_owe": 200.0},
  "top_categories": [{"category_id": "...", "name": "Food", "icon": "restaurant", "color": "#EF4444", "total": 500.0, "count": 3, "percentage": 45.5}],
  "recent_transactions": [ ...5 transactions... ]
}
```
Add:
1. A spent-vs-budget progress bar. Hide it when `has_budgets` is false.
2. A small `PieChart` of `top_categories`.
3. A card: "You're owed ₹X, you owe ₹Y", opening Borrow & Lend.

**Done when:** all three show real numbers, and a brand-new account shows no errors.

### G2. Analytics: Subscriptions tab
**Files:** `app/modules/analytics/views/analytics_view.dart` (line ~264), `app/modules/analytics/controllers/analytics_controller.dart`, `app/core/network/analytics_api_service.dart`

Add a fourth tab from `GET /v1/analytics/subscriptions`:
- `timeline`: 6 months of `{month_name, year, total}`, as a bar chart.
- `by_cost`: subscriptions, most expensive first.
- `renewals`: `{date, name, amount, subscription_id}` for the next 60 days. Group by date for the calendar view.
- `monthly_total`.

**Done when:** the tab shows all three, and tapping a renewal opens that subscription.

### G3. Overview: spending by payment method
**Same files as G2.** Add a bar chart from `GET /v1/analytics/payment-methods?month=11&year=2026`, which returns `{grand_total, methods: [{method, total, count, percentage}]}`.

**Done when:** the chart matches the month selected.

### G4. Trends: weekday and per-category change
**File:** `app/modules/analytics/views/analytics_view.dart` (line ~1003)

`GET /v1/analytics/trends` now also returns:
- `highest_spend_weekday`: `{day, total, count}`, or null with no data. Show "You spend most on Saturdays".
- `category_trends`: every category rather than two, with `name, amount, previous_amount, change_pct, is_up`. Show an up or down arrow and the percentage on each.

**Done when:** both show, and an account with no data doesn't crash.

### G5. Handle "no budget" in category detail
**File:** `app/modules/analytics/views/analytics_category_detail_view.dart` line ~189

`monthly_budget` used to default to a made-up 5000. It's now null when there's no budget. Show **Set a budget** instead of a progress bar.

**Done when:** a category with no budget shows the prompt.

---

## Part H: Export

### H1. Category picker
**Files:** `app/modules/export/controllers/export_controller.dart`, its view

Add a multi-select of categories, all selected by default. Keep the selected ids in `selectedCategoryIds`, which A4 sends. Leave it empty when all are selected.

**Done when:** exporting with only Food selected gives only Food rows.

---

## Part I: Notifications

### I1. Open the right screen when a notification is tapped
**File:** `app/core/services/notification_service.dart` line ~102

Every push now carries `type` plus ids. Replace `_handleNotificationTap`:

| `type` | Data | Open |
|---|---|---|
| `subscription_reminder`, `subscription_renewed`, `subscription_trial_ending` | `subscription_id` | `Routes.SUBSCRIPTION_DETAIL`, arguments: the id |
| `budget_warning`, `budget_exceeded` | `category_id` | `Routes.ANALYTICS_CATEGORY_DETAIL`, arguments as `budget_view.dart` line ~245 passes them |
| `low_balance` | `wallet_id` | `Routes.WALLETS` |
| `expense_saved`, `recurring_due` | `expense_id` | `Routes.TRANSACTION_DETAIL`, arguments: the id |
| `income_added` | `income_id` | `Routes.TRANSACTIONS` |
| `loan_due`, `sms_sent`, `sms_failed`, `settlement` | `contact_id`, `entry_id` | `Routes.CONTACT_LEDGER`, arguments: `contact_id` |
| `daily_summary` | none | `Routes.TRANSACTIONS` |
| `security_*` | none | `Routes.SETTINGS` |
| anything else | | `Routes.NOTIFICATIONS` |

**Done when:** tapping a subscription reminder opens that subscription.

### I2. Handle a tap when the app was closed
**File:** same

Add this after startup finishes:
```dart
final initial = await FirebaseMessaging.instance.getInitialMessage();
if (initial != null) pendingTap = initial.data;
```
Open `pendingTap` after the lock screen is passed, not before: `_unlock()` in `app_lock_controller.dart` is the place. Otherwise a notification could skip the PIN.

**Done when:** tapping a notification with the app closed asks for the PIN, then opens the right screen.

### I3. Show pushes while the app is open
**File:** same, line ~56

FCM doesn't display a notification while the app is in the foreground. In `onMessage`, show it with `flutter_local_notifications`, then refresh the list as it does now.

**Done when:** a push arrives visibly with the app open.

### I4. Update the preferences screen
**File:** `app/modules/account/views/account_views.dart` line ~130

- Remove `weekly_summary`; the server no longer has it.
- Rename `sms_delivery` to **SMS sent confirmations**. It now controls the notification to you. Whether a contact gets an SMS is the per-contact switch from F2.

The other toggles now all do something: `low_balance`, `income_added`, `expense_saved`, `recurring_expense_reminders`, `budget_warnings`, `sub_*`, `loan_due`, `settlement`, `daily_summary`.

**Done when:** the screen no longer shows Weekly summary.

---

## Part K: Statement import and SMS detection

### K1. Statement import
**Files:** `app/modules/statement_import/controllers/statement_import_controller.dart`, `app/modules/statement_import/views/statement_import_view.dart`

The app shouldn't parse files any more. The current code guesses at columns and sends a fake category id.

1. Delete `_parseCsv`, `_parseExcel`, `_mapColumns`, `_findBestMatch`, `_rowToTransaction`, `_parseAmount`, `_parseDate` and the column lists. Remove "Coming Soon in V2" from the view.
2. Pick a `csv` or `xlsx` file, then upload as multipart field `file` to `POST /v1/imports/statement/preview`. A 422 has a message that's safe to show.
3. Show `summary` and the `items` for review. Each item has `type, title, amount, date, payment_method, note, external_id, suggested_category_id, suggested_category, already_imported, possible_duplicate`.
   - Untick and label `already_imported` lines.
   - Label `possible_duplicate` lines "You may have added this already", and leave them for the user to decide.
   - Let the user change a line's category.
4. On confirm, `POST /v1/imports/commit`:
   ```json
   {"source": "statement", "items": [{"type": "expense", "title": "Swiggy", "amount": 649.0, "date": "2026-10-05T00:00:00", "category_id": "...", "payment_method": "upi", "note": "...", "external_id": "..."}]}
   ```
   Send each item's fields back as they came. The reply is `{created_expenses, created_income, skipped_duplicates}`.

Limits: 5 MB and 5000 lines. Old `.xls` and PDF statements aren't supported, and the server says so.

Lines older than the wallet's opening balance are saved for history but don't change the balance, because that balance already includes them. Mention this on the review screen.

**Done when:** a real statement from your bank imports, and importing it again adds nothing. Try one with several header lines above the table.

### K2. SMS detection
**Files:** `app/core/services/sms_service.dart`, `app/modules/dashboard/controllers/dashboard_controller.dart`, `app/modules/dashboard/views/widgets/sms_detection_section.dart`, `app/core/services/hive_crypto.dart`

The server now reads the SMS. Its parser is tested on real bank formats and can be fixed without an app update. It ignores OTPs, adverts, failed payments, bills and personal numbers, so the app doesn't have to.

1. Delete `_knownSenders`, `_debitKeywords`, `_creditKeywords`, `_extractAmount`, `_extractType`, `_extractDescription` and `_isFinancialSms`.
2. On a new SMS, skip it if the sender is all digits or starts with `+`: those never go to the server. Skip it too if the body contains `OTP`, so codes never leave the phone.
3. Otherwise call:
   ```dart
   final r = await dio.post('/v1/imports/sms/parse', data: {
     'sender': message.address,
     'body': message.body,
     'received_at': DateTime.fromMillisecondsSinceEpoch(message.date!).toIso8601String(),
   });
   ```
4. If `r.data['is_transaction'] == true` and `already_imported` is false, add it to the pending list. Store the whole response, because you need `external_id`, `suggested_category_id`, `payment_method`, `date`, `type` and `title` later. The Hive `Transaction` model can't hold these, so store it as JSON text in a `Box<String>`. Add the box name to `hiveBoxes` in `hive_crypto.dart`.
5. No connection? Save `{sender, body, received_at}` in another box, and process it from `connectivity` when back online.
6. **Background:** `smsBackgroundMessageHandler` is empty today, so messages arriving while the app is closed are lost. In it, save the raw message to that same queue box (open Hive first; it runs in a separate isolate), and process the queue on the next app start.
7. **Permission:** don't request SMS permission as soon as the dashboard opens. Show a screen explaining why first, as Play requires. Move `requestPermissionAndStart()` from `dashboard_controller.dart` (line ~24) to that screen's button.
8. **ADD:**
   - Expense: open the form with `{'prefill': true, 'amount': ..., 'title': ..., 'category_id': ..., 'payment_method': ..., 'date': ..., 'external_id': ...}` (A6).
   - Income: there's no form field for the fingerprint, so call `POST /v1/imports/commit` with `{"source": "sms", "items": [one item]}` after the user confirms.
   - Remove it from the pending list on save or on Dismiss.

**Done when:** a real bank SMS appears as a card with the right amount and merchant, ADD creates one expense, and an OTP never reaches the server.

**Tell users:** SMS text goes to your server to be read. It isn't stored or logged. This has to be in your privacy policy and Play's Data safety form.

---

## Part S: Security and platform

### S1. Root detection
**Files:** `pubspec.yaml`, `bootstrap.dart`, new warning screen

Add `flutter_jailbreak_detection`. On a rooted phone, show a warning and hide balances and the PIN screen, as PRD 4.9.1 says. Don't send any details to the server.

**Done when:** a rooted phone sees the warning, and a normal phone sees nothing different.

### S2. Clipboard protection
**Files:** amount fields, such as `app/core/widgets/inputs/app_text_field.dart`

Add `enableInteractiveSelection: false` to amount and balance fields, and to the PIN field. Displayed balances should use `Text`, not `SelectableText`.

**Done when:** you can't long-press to copy an amount.

### S3. Remote Config
**Files:** `bootstrap.dart`, new `app/core/services/remote_config_service.dart`

It's installed and unused. Use it for switches you can flip without an app update. Task S5 depends on it, so keep the package.

```dart
final rc = FirebaseRemoteConfig.instance;
await rc.setConfigSettings(RemoteConfigSettings(
  fetchTimeout: const Duration(seconds: 10),
  minimumFetchInterval: const Duration(hours: 1),
));
await rc.setDefaults({
  'sms_detection_enabled': true,
  'statement_import_enabled': true,
  'ssl_pinning_enabled': true,
});
await rc.activate(); // use the last values straight away, so startup never waits
unawaited(rc.fetch().catchError((_) {})); // new values apply on the next launch
```

Hide the two features when their switch is off. This also gives you a way to turn off SMS detection quickly if Play objects. A change reaches a phone on its second launch after the fetch.

**Done when:** turning a switch off in the Firebase console hides the feature after two restarts.

### S4. Portrait only
**File:** `main.dart`, before `runApp`

```dart
await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
```

**Done when:** rotating the phone doesn't rotate the app.

### S5. SSL pinning
**Files:** `pubspec.yaml`, new `app/core/network/pinned_dio.dart`, `bootstrap.dart`, `app/bindings/app_binding.dart`, `app/core/network/auth_interceptor.dart`, `app/modules/splash/controllers/splash_controller.dart`

The app will trust only the root certificates in `assets/certs/api_roots.crt`, which is already in the repo: Google Trust Services R1 to R4 and Let's Encrypt X1 and X2.

**Why roots and not Render's own certificate:** that certificate expires on 20 Dec 2026 and gets replaced about every 90 days. Pinning it would lock every user out at each renewal. Render's docs say it issues from those two authorities, so these roots survive renewals.

**Already tested:** a Dart test with this file connected to `flux-api.onrender.com` and `letsencrypt.org`, and refused `digicert.com` and `sectigo.com`, which connect fine without the pin.

1. In `pubspec.yaml`, add under `assets:`
   ```yaml
       - assets/certs/
   ```

2. Create `app/core/network/pinned_dio.dart`:
   ```dart
   import 'dart:io';

   import 'package:dio/dio.dart';
   import 'package:dio/io.dart';
   import 'package:firebase_crashlytics/firebase_crashlytics.dart';
   import 'package:flutter/services.dart';

   SecurityContext? _pinnedContext;

   /// Call once during startup, before any Dio is created.
   Future<void> loadCertificatePins({required bool enabled}) async {
     if (!enabled) return;
     final data = await rootBundle.load('assets/certs/api_roots.crt');
     _pinnedContext = SecurityContext(withTrustedRoots: false)
       ..setTrustedCertificatesBytes(
         data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
       );
   }

   /// Every Dio that talks to our API must come from here.
   Dio createApiDio(BaseOptions options) {
     final dio = Dio(options);
     final context = _pinnedContext;
     if (context != null && options.baseUrl.startsWith('https://')) {
       dio.httpClientAdapter = IOHttpClientAdapter(
         createHttpClient: () => HttpClient(context: context),
       );
     }
     dio.interceptors.add(InterceptorsWrapper(onError: (error, handler) {
       if (error.error is HandshakeException) {
         // Tells you if Render ever moves to a certificate authority we don't trust.
         FirebaseCrashlytics.instance.recordError(
           error.error, error.stackTrace, reason: 'certificate pin failed',
         );
       }
       handler.next(error);
     }));
     return dio;
   }
   ```

3. **Replace all three places that create a Dio** with `createApiDio(...)`:
   - `app/bindings/app_binding.dart` line 20
   - `app/core/network/auth_interceptor.dart` line 109
   - `app/modules/splash/controllers/splash_controller.dart` line 181

   The last two send the refresh token. If you miss them, the most sensitive request in the app stays unpinned, and nothing will look wrong.

4. In `bootstrap.dart`, after the Remote Config setup from S3 and **before** `AppBinding.init()`:
   ```dart
   await loadCertificatePins(enabled: rc.getBool('ssl_pinning_enabled'));
   ```

**Done when, in this order:**
1. The app works normally against the deployed backend.
2. Set `API_BASE_URL=https://www.digicert.com` in `.env` and try to log in. It must fail straight away with `CERTIFICATE_VERIFY_FAILED` in the logs. A 404 means the pin isn't active.
3. Set `ssl_pinning_enabled` to false in Firebase and open the app twice. The same login now gets a 404, which proves the emergency switch works.
4. Put `API_BASE_URL` and the switch back.

**If the app ever can't connect after this ships:**
1. Crashlytics shows `certificate pin failed`. Check the chain with the command in `Docs/LAUNCH_CHECKLIST.md`.
2. Set `ssl_pinning_enabled` to false in Firebase. Users recover on their second launch.
3. Add the new root to `api_roots.crt` and release an update.
4. Turn the switch back on once most users have updated.

**What this doesn't protect:** the switch comes from Firebase, so someone who could fake Firebase's own certificate could also turn the pin off. I kept it because without it, a Render change would lock out every user until a Play update reaches them. To remove it, drop the flag and always pass `enabled: true`.

If you move to a custom domain later, this file should still work, because Render's docs name the same two authorities for custom domains. Test it first anyway.

### S6. View subscriptions and borrow/lend offline
**Files:** new `app/core/network/offline_cache_interceptor.dart`, `app/bindings/app_binding.dart`, `app/core/services/hive_crypto.dart`, `app/modules/auth/controllers/auth_controller.dart`

Also fixes a hidden bug: `Transaction.fromJson` needs `id`, `type` and `walletId`, which the API doesn't send, so the existing transaction cache silently stays empty.

One interceptor covers every screen:
```dart
class OfflineCacheInterceptor extends Interceptor {
  OfflineCacheInterceptor(this.box);
  final Box<String> box;

  static const _paths = [
    '/v1/subscriptions/', '/v1/contacts', '/v1/ledger', '/v1/analytics/home',
    '/v1/wallet', '/v1/categories', '/v1/expenses',
  ];

  bool _cacheable(RequestOptions o) =>
      o.method == 'GET' && _paths.any(o.path.startsWith);

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (_cacheable(response.requestOptions)) {
      box.put(response.requestOptions.uri.toString(), jsonEncode(response.data));
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final cached = box.get(err.requestOptions.uri.toString());
    final offline = err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout;
    if (offline && cached != null && _cacheable(err.requestOptions)) {
      handler.resolve(Response(
        requestOptions: err.requestOptions,
        data: jsonDecode(cached),
        statusCode: 200,
      ));
      return;
    }
    handler.next(err);
  }
}
```
1. Add `http_cache` to `hiveBoxes`, open it as `Box<String>` with `encryptionCipher: hiveCipher`, and add the interceptor in `app_binding.dart`.
2. **Important:** clear this box in `clearSession` (`auth_controller.dart` line ~158), or the next person to sign in on that phone sees the previous user's data.

**Done when:** in airplane mode, Subscriptions and Borrow & Lend show what you last saw.

### S7. Clear sensitive data when the app goes to the background
**Files:** `app/core/services/app_lock_guard.dart`, PIN controllers

When the guard sees `AppLifecycleState.paused`, clear typed PIN input (`input.value = ''`) in the lock and change-PIN controllers, and any PIN you saved in a field in A2.

**Done when:** a half-typed PIN is gone when you come back.

---

## Part L: Clean-up

### L1. Remove what's no longer used
**Files:** `pubspec.yaml`, `app/routes/`, `android/app/src/main/AndroidManifest.xml`

Nothing in `lib/` imports these today, so they can go now:
- `sign_in_with_apple`, `syncfusion_flutter_pdf`, `pdf`

After K1:
- `csv`, `excel`, `string_similarity`

Also:
- The `COMING_SOON` route and `app/modules/coming_soon/`: nothing navigates there.
- `WRITE_EXTERNAL_STORAGE` and `READ_EXTERNAL_STORAGE` in the manifest, if the app still works without them after A4. Play looks harder at apps asking for these.

**Done when:** `flutter pub get` and a build still work.

---

## Part T: Testing

### T1. Add these automated tests
- `test/sms_prefilter_test.dart`: phone-number senders and OTP messages are never sent to the server.
- `test/pin_hash_test.dart`: a saved PIN verifies, a wrong one doesn't, and an old-format hash upgrades.
- `test/pinned_dio_test.dart`: `createApiDio` refuses a host outside the pinned roots. Load the file with `File('assets/certs/api_roots.crt')`, since tests can't use `rootBundle` without setup.
- `test/widgets/`: a widget test for the Home budget bar with and without budgets, and for the low-balance red state.
- `integration_test/smoke_test.dart`: one flow from login to adding an expense to seeing it in the list.

The PRD also asks for golden tests. I'd leave those until the design has settled, because they fail on every UI change.

### T2. Test on a real phone before release
Run the debug build against the deployed backend, then go through this list:

**Login:** register with email and code. Log in with email, then Google. Forgot password. New password reuse is refused.

**Lock:** close the app and reopen it, and the PIN is asked. Leave it in the background for 1 minute, and it locks, returning to the same screen with a half-filled form intact. Taking a bill photo doesn't lock it. Wrong PIN 5 times waits 30 seconds. 15 times locks it, and the email code unlocks it.

**Money:** add, edit, delete and restore an expense, checking the balance each time. Add a backdated expense and check it lands in the right month. Add income, then recurring salary. Adjust the wallet with the PIN.

**Offline:** airplane mode, add an expense, turn it back on, and check it syncs. Check the screens from S6 load.

**Subscriptions:** add a normal one, a trial, and one due in 3 days. Check the reminder arrives the next morning.

**Borrow and lend:** lend, borrow with and without Add to wallet, part-settle, edit, delete. Check the contact receives the SMS on a real Indian number.

**Import:** a real statement from your bank, then the same one again. A real bank SMS, an OTP, and an advert.

**Export:** Excel, PDF and CSV each open and share.

**Notifications:** tap one with the app open, in the background, and fully closed.

**SSL pinning:** the four checks in S5, on the release build.

**Delete account:** the data is gone, and logging in again fails.

---

## Quick reference: every API change

**Changed** (the app must follow):

| Endpoint | Change |
|---|---|
| `POST /v1/auth/verify-email`, `/resend-otp`, `/forgot-password` | JSON body instead of URL (A1) |
| `POST /v1/auth/setup-pin` | Needs `current_pin` when changing (A2) |
| `POST /v1/auth/verify-pin` | Can now return 429 and 423 (B2) |
| `POST /v1/auth/register` | Server enforces the password rule, ignores `auth_provider` |
| `POST /v1/auth/login`, `/google/token` | `user` no longer contains hashes. Adds `has_pin`, `pin_locked` |
| `POST /v1/ledger`, `/settle` | `send_sms` now defaults to true (A3) |
| `POST /v1/export/transactions` | Returns the file (A4) |
| `GET /v1/wallet/history` | Now `[{date, balance}]`, 30 days. The chart can use this instead of working it out |
| `GET /v1/analytics/category-detail/{id}` | `monthly_budget` can be null (G5) |
| `GET /v1/wallet` | "spent" no longer includes lending or manual adjustments. Adds `low_balance_threshold`, `is_low` |
| Notification preferences | `weekly_summary`, `monthly_import`, `parse_status` and `app_updates` removed |
| Wallet transaction `source` | New values `borrowed`, `repayment_paid` |

**New:**

| Endpoint | Task |
|---|---|
| `POST /v1/auth/forgot-pin`, `/reset-pin` | B3 |
| `GET, POST /v1/income/?recurring=`, `GET /v1/income/{id}` | C3, C4 |
| `GET /v1/expenses/recurring`, `PATCH, DELETE /v1/expenses/{id}/recurrence` | D4 |
| Filters on `GET /v1/expenses` and `GET /v1/wallet/transactions` | D2 |
| `GET, PUT /v1/ledger/sms-templates` | F3 |
| `POST /v1/contacts/import` | F4 |
| `GET /v1/analytics/home` | G1 |
| `GET /v1/analytics/budget-status` | Budget screen |
| `GET /v1/analytics/subscriptions` | G2 |
| `GET /v1/analytics/payment-methods` | G3 |
| `POST /v1/imports/statement/preview`, `/sms/parse`, `/commit` | K1, K2 |
