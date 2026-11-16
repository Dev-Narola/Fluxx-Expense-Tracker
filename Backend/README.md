# Flux Backend

FastAPI, MongoDB (Beanie) and Upstash. One web service; QStash calls it on a schedule
for periodic jobs.

## Run the tests

No database or accounts needed: they run on an in-memory MongoDB.

```bash
pip install -r requirements-dev.txt
python -m pytest tests/ -q
```

## Run locally

Copy `.env.example` to `.env`, fill in `MONGODB_URI`, then:

```bash
uvicorn app.main:app --reload
```

With `DEBUG=True`, OTP codes print to the console instead of being emailed, and API docs
are at `/docs`.

## Layout

| Path | What's there |
|---|---|
| `app/routers/` | HTTP endpoints, one file per feature |
| `app/services/` | Business logic and outside services (Twilio, FCM, Cloudinary) |
| `app/background/jobs.py` | Scheduled jobs, run through `/internal/tasks/{name}` |
| `app/models/` | MongoDB documents |
| `scripts/register_qstash_schedules.py` | Creates the QStash schedules. Safe to re-run |

## Deploying

See `Docs/LAUNCH_CHECKLIST.md`. `ENVIRONMENT=production` refuses to start with the default
`JWT_SECRET_KEY`.
