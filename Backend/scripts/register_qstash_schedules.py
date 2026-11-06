"""
Register QStash Schedules for Flux's periodic jobs.

Run this **once per environment** after the first successful deploy.
It is idempotent: if a schedule with the same ``destination`` already
exists, QStash returns 200 with the existing schedule id; if the
``destination`` has changed it updates. Safe to re-run.

Required env vars:

* ``QSTASH_TOKEN``                  — from Upstash console → QStash.
* ``QSTASH_CURRENT_SIGNING_KEY``    — same source.
* ``APP_URL``                       — e.g. ``https://flux-api-4vx2.onrender.com``.

Usage:

    cd Backend
    $env:QSTASH_TOKEN = "..."
    $env:QSTASH_CURRENT_SIGNING_KEY = "..."
    $env:APP_URL = "https://flux-api-4vx2.onrender.com"
    python scripts/register_qstash_schedules.py

curl equivalent (one per schedule):

    curl -X POST "https://qstash.upstash.io/v2/schedules/$APP_URL/internal/tasks/process_subscriptions" \
      -H "Authorization: Bearer $QSTASH_TOKEN" \
      -H "Upstash-Cron: 0 9 * * *" \
      -H "Upstash-Schedule-Id: flux-process-subscriptions-daily"
"""
from __future__ import annotations

import asyncio
import os
import sys
from typing import Any, Dict, List

import httpx

QSTASH_BASE = "https://qstash.upstash.io/v2"

# Cron times are UTC. India (v1's only market) is UTC+5:30, so 03:30 is 09:00 IST
# and 15:30 is 21:00 IST.
def _schedule(task: str, cron: str) -> Dict[str, str]:
    return {
        "schedule_id": f"flux-{task.replace('_', '-')}",
        "destination_path": f"/internal/tasks/{task}",
        "cron": cron,
    }


SCHEDULES: List[Dict[str, str]] = [
    _schedule("process_recurring_expenses", "0 0 * * *"),
    _schedule("process_recurring_income", "5 0 * * *"),
    _schedule("purge_deleted_expenses", "30 0 * * *"),
    _schedule("process_subscriptions", "30 3 * * *"),
    _schedule("process_due_reminders", "35 3 * * *"),
    _schedule("send_daily_summaries", "30 15 * * *"),
    # Also keeps the Render Free service awake from 06:30 to 00:30 IST. Running it all
    # night too would use about 744 of the 750 free hours in a month, and Render
    # suspends the service for the rest of the month if they run out.
    _schedule("process_pending_notifications", "*/14 1-18 * * *"),
]


async def _list_existing(client: httpx.AsyncClient) -> List[Dict[str, Any]]:
    r = await client.get("/schedules")
    r.raise_for_status()
    return r.json()


async def _create_or_update(
    client: httpx.AsyncClient, schedule: Dict[str, str], app_url: str
) -> Dict[str, Any]:
    destination = app_url.rstrip("/") + schedule["destination_path"]
    # QStash API: destination in the path, cron + id in headers. Re-posting
    # with an existing Upstash-Schedule-Id updates that schedule in place.
    r = await client.post(
        f"/schedules/{destination}",
        headers={
            "Upstash-Cron": schedule["cron"],
            "Upstash-Schedule-Id": schedule["schedule_id"],
        },
        json={},
    )
    r.raise_for_status()
    return {"scheduleId": r.json().get("scheduleId"), "cron": schedule["cron"]}


async def main() -> int:
    token = os.getenv("QSTASH_TOKEN", "")
    app_url = os.getenv("APP_URL", "")
    if not token or not app_url:
        print(
            "ERROR: QSTASH_TOKEN and APP_URL must be set in the environment.\n"
            "  QSTASH_TOKEN comes from https://console.upstash.com/qstash\n"
            "  APP_URL is the public URL of this Render service "
            "(e.g. https://flux-api-4vx2.onrender.com).",
            file=sys.stderr,
        )
        return 1

    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(base_url=QSTASH_BASE, headers=headers, timeout=30.0) as client:
        existing = await _list_existing(client)
        existing_ids = {s.get("scheduleId") for s in existing}
        print(f"Existing schedules in QStash: {len(existing)}")

        for sched in SCHEDULES:
            sid = sched["schedule_id"]
            if sid in existing_ids:
                print(f"  ↻ {sid} already registered — updating cron")
            else:
                print(f"  + {sid} — creating")
            result = await _create_or_update(client, sched, app_url)
            print(f"    → {result.get('scheduleId')} cron={result.get('cron')}")

    print("\nDone. QStash will hit your /internal/tasks/* routes per the cron schedules above.")
    print("Verify by watching the Render logs for incoming POSTs to /internal/tasks/*.")
    return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))