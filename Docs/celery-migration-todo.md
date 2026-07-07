# Celery → QStash Migration Notes

This document tracks the migration of Flux's background-task system
from Celery (worker + beat + Redis broker) to QStash (HTTP-only
delivery + cron schedules). It exists so the choices made during the
migration are auditable and the remaining work is clear.

## What changed

| Concern | Before (Celery) | After (QStash) |
|---|---|---|
| Task dispatch | `task.delay(...)` / `task.apply_async(...)` | `await publish_task(name, payload)` |
| Periodic jobs | Celery beat process with `crontab(...)` | QStash Schedules (cron strings) |
| Task runner | Long-lived `celery worker` process | Stateless `/internal/tasks/<name>` HTTP route |
| Retry / DLQ | Celery `max_retries` + autoretry | QStash `retries` query param + DLQ |
| Broker | Redis (TCP) | Upstash REST (HTTP) for cache, no broker |
| Long-running persistence | Beanie initialised in worker process | Beanie initialised in web process (already there) |

## Files added

- `app/services/qstash_client.py` — QStash publish helper.
- `app/utils/qstash_verify.py` — HMAC-SHA256 signature verifier.
- `app/routers/internal.py` — `/internal/tasks/<name>` route registry.
- `scripts/register_qstash_schedules.py` — one-time schedule setup.
- `app/background/__init__.py` — package marker for the task modules.

## Files removed

- `app/celery_worker.py` — Celery app, beat schedule, Beanie init.
- `app/core/celery_app.py` — compatibility shim (no longer needed).

## Files changed

- `app/core/redis.py` — rewritten to use Upstash REST instead of `redis.asyncio`.
- `app/background/export_tasks.py` — single async function `process_export`.
- `app/background/notification_tasks.py` — async `enqueue_notification` + QStash.
- `app/background/maintenance_tasks.py` — three async functions, no decorators.
- `app/routers/export.py` — calls `publish_task("process_export_job", ...)`.
- `app/main.py` — registers internal router; removes in-process scheduler.
- `app/core/config.py` — adds `UPSTASH_*`, `QSTASH_*`, `APP_URL`, `MAINTENANCE_BATCH_SIZE`.
- `requirements.txt` — removes `celery[redis]`, `flower`, `redis[hiredis]`.

## ⚠️ Serverless timeout risk (TO DO before scaling)

The three periodic jobs in `app/background/maintenance_tasks.py` each
iterate over all users in a single invocation:

| Task | Cadence | Body |
|---|---|---|
| `process_recurring_expenses` | daily 00:00 UTC | clones recurring expenses, advances `next_date` |
| `process_subscriptions` | daily 09:00 UTC | bills subscriptions, fires renewal/trial reminders |
| `process_pending_notifications` | every 15 min | drains the `Notification` queue |

Each request runs inside Render's request budget:

- Free tier web service: ~30 s, then Render returns 504.
- Starter tier web service: ~100 s.

QStash will retry a 5xx up to its configured `retries` (default 3), but
each retry burns the same timeout budget. If a single invocation
exceeds the budget, the job will fail three times in a row and the
remaining work for that cycle is silently lost.

### Recipe (implement when MAU > ~500)

1. Add a ``batch_size`` and ``cursor`` parameter to each affected
   ``SchedulerService`` method.
2. Cursor format suggestion:
   - ``process_recurring_expenses`` → last processed expense id.
   - ``process_subscriptions`` → last processed subscription id.
   - ``process_pending_notifications` → last processed notification id.
3. Each method returns ``{"has_more": bool, "next_cursor": str}``.
4. ``maintenance_tasks`` wrappers re-publish themselves with the new
   cursor when ``has_more`` is True, with a 5-second QStash delay so
   we don't hot-loop the web service.

The hooks (``MAINTENANCE_BATCH_SIZE`` env var, ``publish_task(...)``
re-publish) are already in place — only the SchedulerService methods
need pagination logic added.

## Why the new approach is safe today

For a user base under ~500 active monthly users, each maintenance job
completes well under 30 seconds. The first deploy can ship as-is and
the upgrade recipe above is only needed when telemetry shows the jobs
approaching the timeout.
