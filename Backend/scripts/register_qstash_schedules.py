"""
Register Flux's QStash schedules by hand.

The server already does this every time it starts, so you normally don't need
this script. It's here for checking: it prints what it registered.

    cd Backend
    $env:QSTASH_TOKEN = "..."
    $env:APP_URL = "https://flux-api-4vx2.onrender.com"
    python scripts/register_qstash_schedules.py
"""
from __future__ import annotations

import asyncio
import os
import sys

sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app.services.qstash_schedules import SCHEDULES, register_schedules  # noqa: E402


async def main() -> int:
    token = os.getenv("QSTASH_TOKEN", "")
    app_url = os.getenv("APP_URL", "")
    if not token or not app_url:
        print(
            "ERROR: QSTASH_TOKEN and APP_URL must be set in the environment.
"
            "  QSTASH_TOKEN comes from https://console.upstash.com/qstash
"
            "  APP_URL is the public URL of this Render service "
            "(e.g. https://flux-api-4vx2.onrender.com).",
            file=sys.stderr,
        )
        return 1
    count = await register_schedules(token, app_url)
    for schedule in SCHEDULES:
        print(f"  {schedule['schedule_id']}  cron={schedule['cron']}")
    print(f"
Done: {count} schedules registered.")
    return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))
