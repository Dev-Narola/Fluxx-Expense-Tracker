"""QStash schedules for the periodic jobs.

The server registers these every time it starts (see main.lifespan), so there's
nothing to run by hand. Re-posting a schedule with the same Upstash-Schedule-Id
updates it in place, so repeating this is safe.
"""
from __future__ import annotations

from typing import Dict, List, Optional

import httpx

QSTASH_BASE = "https://qstash.upstash.io/v2"


def _schedule(task: str, cron: str) -> Dict[str, str]:
    return {
        "schedule_id": f"flux-{task.replace('_', '-')}",
        "destination_path": f"/internal/tasks/{task}",
        "cron": cron,
    }


# Cron times are UTC. India (v1's only market) is UTC+5:30, so 03:30 is 09:00 IST
# and 15:30 is 21:00 IST.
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


async def register_schedules(
    token: str, app_url: str, transport: Optional[httpx.AsyncBaseTransport] = None
) -> int:
    """Create or update every schedule. Returns how many were registered."""
    async with httpx.AsyncClient(
        base_url=QSTASH_BASE,
        headers={"Authorization": f"Bearer {token}"},
        timeout=30.0,
        transport=transport,
    ) as client:
        for schedule in SCHEDULES:
            destination = app_url.rstrip("/") + schedule["destination_path"]
            r = await client.post(
                f"/schedules/{destination}",
                headers={
                    "Upstash-Cron": schedule["cron"],
                    "Upstash-Schedule-Id": schedule["schedule_id"],
                },
                json={},
            )
            r.raise_for_status()
    return len(SCHEDULES)
