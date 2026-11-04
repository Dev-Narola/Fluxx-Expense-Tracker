# Flux — Mobile (Flutter, Android-first)

## Run locally

```
cp .env.example .env          # set API_BASE_URL (http://10.0.2.2:8000 for a local backend on the emulator)
flutter pub get
flutter run
```

Debug builds allow plain `http://`; release builds are HTTPS-only.

## Checks

```
flutter analyze
flutter test
```

## Release

See `../Docs/LAUNCH_CHECKLIST.md` (signing key, AdMob app id, privacy-policy URLs).
