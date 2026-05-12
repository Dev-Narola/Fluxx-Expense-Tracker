# Tech Stack — Expense Tracker App

---

## Flutter (Frontend)

### Core
| Package | Version | Purpose |
|---|---|---|
| `flutter` | SDK | UI framework (iOS + Android) |
| `dart` | 3.x | Language |

### State Management
| Package | Purpose |
|---|---|
| `get` (GetX) | State management, routing, dependency injection |

### API Integration
| Package | Purpose |
|---|---|
| `retrofit` | Type-safe HTTP client (annotation-based) |
| `dio` | HTTP client (Retrofit runs on top of Dio) |
| `json_annotation` | Annotations for JSON serialization |
| `json_serializable` | Code-gen for `fromJson` / `toJson` |
| `build_runner` | Runs code generation (`json_serializable`, `retrofit`) |

> **How it works:** Every API endpoint is defined as an abstract Retrofit interface. `@JsonSerializable()` generates `fromJson`/`toJson` for every model. Run `flutter pub run build_runner build` to regenerate after any model change.

### Local Storage (Offline-first)
| Package | Purpose |
|---|---|
| `hive` | Fast key-value local database |
| `hive_flutter` | Flutter adapter for Hive |
| `hive_generator` | Code-gen for Hive type adapters |
| `flutter_secure_storage` | Encrypted storage for tokens, PIN, initial balance |

### Authentication & Security
| Package | Purpose |
|---|---|
| `local_auth` | Biometric (fingerprint / Face ID) |
| `google_sign_in` | Google OAuth login |
| `sign_in_with_apple` | Apple Sign-in |
| `flutter_jailbreak_detection` | Root / jailbreak detection |
| `ssl_pinning_plugin` | Certificate pinning (MITM protection) |

### Navigation
| Package | Purpose |
|---|---|
| `go_router` | Declarative routing with auth guards |

### UI & Charts
| Package | Purpose |
|---|---|
| `fl_chart` | Line, bar, pie charts for dashboard |
| `cached_network_image` | Bill image loading with cache |
| `image_picker` | Camera / gallery bill capture |
| `flutter_svg` | SVG icon support |
| `shimmer` | Loading skeleton placeholders |
| `intl` | Currency and date formatting |

### Notifications
| Package | Purpose |
|---|---|
| `flutter_local_notifications` | Local push notifications (reminders, alerts) |
| `firebase_messaging` | FCM remote push notifications |

### Export & Files
| Package | Purpose |
|---|---|
| `excel` | Generate `.xlsx` expense reports |
| `pdf` | Generate PDF summaries |
| `path_provider` | Device file path access |
| `share_plus` | Share exported files |
| `open_filex` | Open files from device |

### Ads (v1 Monetization)
| Package | Purpose |
|---|---|
| `google_mobile_ads` | AdMob banner + rewarded ads |

### Crash & Analytics
| Package | Purpose |
|---|---|
| `firebase_crashlytics` | Crash reporting |
| `firebase_analytics` | User event tracking |
| `firebase_remote_config` | Feature flags without app update |

### Utilities
| Package | Purpose |
|---|---|
| `connectivity_plus` | Detect online / offline state |
| `package_info_plus` | App version info |
| `permission_handler` | Camera, notification permissions |
| `uuid` | Generate unique IDs locally |
| `crypto` | AES-256 local data encryption |

---

## FastAPI (Backend)

### Core
| Package | Version | Purpose |
|---|---|---|
| `fastapi` | 0.111+ | Web framework |
| `uvicorn` | latest | ASGI server |
| `python` | 3.12 | Language |
| `pydantic` | v2 | Request/response validation |
| `pydantic-settings` | v2 | `.env` config management |

### Database
| Package | Purpose |
|---|---|
| `motor` | Async MongoDB driver |
| `beanie` | Async ODM on top of Motor |
| `redis[asyncio]` / `aioredis` | Cache, OTP, rate-limit state, Celery broker |

### Authentication
| Package | Purpose |
|---|---|
| `python-jose[cryptography]` | JWT creation and verification |
| `passlib[bcrypt]` | Password hashing |
| `authlib` | Google / Apple OAuth 2.0 |
| `pyotp` | TOTP / OTP generation |

### Background Tasks
| Package | Purpose |
|---|---|
| `celery` | Async task queue (SMS, auto-deduct) |
| `apscheduler` | Cron-style scheduled jobs (daily reminder scan) |
| `flower` | Celery task monitoring dashboard |

### File & Image
| Package | Purpose |
|---|---|
| `cloudinary` | Bill image upload, CDN delivery |
| `python-multipart` | Multipart file upload handling |
| `pillow` | Image pre-processing before OCR |
| `google-cloud-vision` | OCR on bill photos (auto-fill amount/merchant) |

### Export
| Package | Purpose |
|---|---|
| `openpyxl` | Generate Excel exports server-side |
| `reportlab` | Generate PDF reports |

### SMS & Notifications
| Package | Purpose |
|---|---|
| `twilio` | SMS for borrow/lend transactions |
| `firebase-admin` | FCM push notifications from server |

### Security & Middleware
| Package | Purpose |
|---|---|
| `slowapi` | Rate limiting per IP / user |
| `python-dotenv` | Environment variable loading |
| `cryptography` | AES-256 encryption utilities |

### Dev & Testing
| Package | Purpose |
|---|---|
| `pytest` | Unit and integration testing |
| `httpx` | Async test client for FastAPI |
| `faker` | Test data generation |

---

## Database Layer

### MongoDB Atlas
- Primary data store for all collections
- Collections: `users`, `expenses`, `expense_categories`, `subscriptions`, `borrow_ledger`, `contacts`, `wallet_transactions`, `sms_logs`
- Indexed on `user_id`, `date`, `category_id` for fast queries

### Redis
- JWT token blacklist (logout / rotation)
- OTP expiry (TTL-based auto-delete)
- Rate limiting counters
- Celery message broker

### Hive (Device-side)
- Offline expense cache
- Wallet balance snapshot history
- Subscription list cache
- Syncs to API on reconnect

### Cloudinary
- Bill image storage
- Auto-compression on upload
- CDN delivery to app

---

## External Services

| Service | Purpose |
|---|---|
| Google OAuth 2.0 | Social login |
| Apple Sign-in | Social login (required for iOS App Store) |
| Firebase Auth | Token management |
| Firebase FCM | Remote push notifications |
| Firebase Crashlytics | Crash reports |
| Firebase Remote Config | Feature flags |
| Firebase Analytics | User behaviour tracking |
| Twilio | SMS for borrow/lend flow |
| Google Cloud Vision API | OCR on bill photos |
| AdMob | Banner + rewarded ads |
| Cloudinary | Image storage and CDN |
| Sentry (optional) | Backend error tracking |

---

## Infrastructure & DevOps

| Tool | Purpose |
|---|---|
| Nginx | Reverse proxy, SSL termination, rate limiting, CORS |
| Docker + Docker Compose | Containerise FastAPI + Redis + worker |
| GitHub Actions | CI/CD pipeline (test → build → deploy) |
| Railway / Render | Cloud hosting for FastAPI backend |
| Let's Encrypt | Free SSL certificate |
| MongoDB Atlas | Managed cloud database |

---

## API Integration Pattern (Flutter)

```
lib/
  data/
    models/
      expense_model.dart          ← @JsonSerializable()
      expense_model.g.dart        ← generated by build_runner
    sources/
      remote/
        expense_api.dart          ← @RestApi() Retrofit interface
        expense_api.g.dart        ← generated by build_runner
      local/
        expense_hive.dart         ← Hive adapter
    repositories/
      expense_repository_impl.dart
  domain/
    repositories/
      expense_repository.dart     ← abstract interface
    usecases/
      add_expense_usecase.dart
  presentation/
    controllers/
      expense_controller.dart     ← GetX controller
    screens/
      expense_screen.dart
```

**Model example:**
```dart
@JsonSerializable()
class ExpenseModel {
  final String id;
  final String title;
  final double amount;
  final String categoryId;
  final DateTime date;
  @JsonKey(name: 'bill_url')
  final String? billUrl;

  ExpenseModel({...});

  factory ExpenseModel.fromJson(Map<String, dynamic> json) =>
      _$ExpenseModelFromJson(json);

  Map<String, dynamic> toJson() => _$ExpenseModelToJson(this);
}
```

**Retrofit interface example:**
```dart
@RestApi()
abstract class ExpenseApi {
  factory ExpenseApi(Dio dio, {String baseUrl}) = _ExpenseApi;

  @GET('/expenses')
  Future<List<ExpenseModel>> getExpenses(
    @Query('from') String from,
    @Query('to') String to,
  );

  @POST('/expenses')
  Future<ExpenseModel> addExpense(@Body() ExpenseModel expense);

  @PUT('/expenses/{id}')
  Future<ExpenseModel> updateExpense(
    @Path('id') String id,
    @Body() ExpenseModel expense,
  );

  @DELETE('/expenses/{id}')
  Future<void> deleteExpense(@Path('id') String id);
}
```

---

## Build Commands

```bash
# Generate Retrofit + JsonSerializable code
flutter pub run build_runner build --delete-conflicting-outputs

# Watch mode during development
flutter pub run build_runner watch --delete-conflicting-outputs

# Install backend dependencies
pip install -r requirements.txt

# Start Redis server (ensure Redis is installed and running)
redis-server

# Run FastAPI dev server
uvicorn app.main:app --reload --port 8000

# Run Celery worker (in another terminal)
celery -A app.tasks.worker worker --loglevel=info

# Run scheduled jobs (in another terminal)
celery -A app.tasks.worker beat --loglevel=info

# Optional: Celery monitoring (Flower)
celery -A app.tasks.worker flower --port=5555
```

---

## Version Control Strategy

| Branch | Purpose |
|---|---|
| `main` | Production-ready code only |
| `develop` | Integration branch |
| `feature/xxx` | Individual feature branches |
| `hotfix/xxx` | Emergency production fixes |

CI runs on every PR to `develop`: lint → unit tests → build APK. Deploy to production triggers on merge to `main`.

---

*Last updated: v1.0 — Expense Tracker (Play Store release build)*
