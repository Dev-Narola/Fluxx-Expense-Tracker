"""
Register QStash Schedules for Flux's periodic jobs.

Run this **once per environment** after the first successful deploy.
It is idempotent: if a schedule with the same ``destination`` already
exists, QStash returns 200 with the existing schedule id; if the
``destination`` has changed it updates. Safe to re-run.

Required env vars:

* ``QSTASH_TOKEN``                  — from Upstash console → QStash.
* ``QSTASH_CURRENT_SIGNING_KEY``    — same source.
* ``APP_URL``                       — e.g. ``https://flux-api.onrender.com``.

Usage:

    cd Backend
    $env:QSTASH_TOKEN = "..."
    $env:QSTASH_CURRENT_SIGNING_KEY = "..."
    $env:APP_URL = "https://flux-api.onrender.com"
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

# (schedule_id, path, cron)
SCHEDULES: List[Dict[str, str]] = [
    {
        "schedule_id": "flux-process-recurring-expenses-daily",
        "destination_path": "/internal/tasks/process_recurring_expenses",
        "cron": "0 0 * * *",          # 00:00 UTC daily
    },
    {
        "schedule_id": "flux-process-subscriptions-daily",
        "destination_path": "/internal/tasks/process_subscriptions",
        "cron": "0 9 * * *",          # 09:00 UTC daily
    },
    {
        "schedule_id": "flux-process-pending-notifications",
        "destination_path": "/internal/tasks/process_pending_notifications",
        "cron": "*/15 * * * *",       # every 15 minutes
    },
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
            "(e.g. https://flux-api.onrender.com).",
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