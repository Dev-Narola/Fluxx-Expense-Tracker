"""
Background export jobs.

Two entry points are provided:

1. ``process_export_job`` — a *synchronous* Celery task. The worker process
   wraps the async helper with ``asyncio.run`` so we can use Beanie / Motor
   from inside a prefork worker.

2. ``process_export_async`` — pure async helper, suitable for in-process
   FastAPI ``BackgroundTasks`` when a quick dispatch is acceptable and
   durability is not required.

For durability (recommended), callers should use ``process_export_job.delay(...)``
and let the Celery worker handle it.
"""
from __future__ import annotations

import asyncio
import logging
import os
import traceback
from datetime import date

from beanie import PydanticObjectId

from app.celery_worker import celery_app, ensure_beanie_initialized
from app.models.user import User
from app.services.export_service import ExportService
from app.services.email_export_service import EmailExportService

logger = logging.getLogger(__name__)


async def _run_export(
    user_id: str,
    start_date: date,
    end_date: date,
    format_type: str,
    filter_type: str,
    job_id: str,
) -> str | None:
    """Async worker that performs the actual export + email."""
    try:
        user = await User.get(PydanticObjectId(user_id))
    except Exception as exc:
        logger.exception("Export job %s: could not load user %s: %s", job_id, user_id, exc)
        return None

    if user is None:
        logger.error("Export job %s: user %s not found.", job_id, user_id)
        return None

    try:
        filepath = await ExportService.generate_export_file(
            user=user,
            start_date=start_date,
            end_date=end_date,
            format_type=format_type,
            filter_type=filter_type,
            job_id=job_id,
        )
        logger.info("Export %s: file generated at %s", job_id, filepath)
        email_sent = await EmailExportService.send_export_email(
            user_email=user.email,
            filepath=filepath,
            format_type=format_type,
        )
        if not email_sent:
            raise RuntimeError("export email was not sent")
        logger.info("Export job %s completed.", job_id)
        return filepath
    except Exception as exc:
        logger.exception(
            "Export job %s failed: %s\n%s",
            job_id,
            exc,
            traceback.format_exc(),
        )
        # Surface a best-effort failure email so the user knows.
        try:
            await EmailExportService.send_export_failure_email(
                user_email=user.email, job_id=job_id
            )
        except Exception:  # pragma: no cover
            logger.exception("Could not send failure email for job %s", job_id)
        raise


# ── Celery task (sync wrapper for prefork workers) ─────────────────────
@celery_app.task(  # type: ignore[misc]
    name="app.background.export_tasks.process_export_job",
    bind=True,
    autoretry_for=(ConnectionError, TimeoutError),
    retry_backoff=True,
    retry_backoff_max=300,
    retry_jitter=True,
    max_retries=3,
    acks_late=True,
)
def process_export_job(
    self,
    user_id: str,
    start_date_iso: str,
    end_date_iso: str,
    format_type: str,
    filter_type: str,
    job_id: str,
) -> str | None:
    """Celery entrypoint — runs the async export inside asyncio.run."""
    from datetime import datetime

    ensure_beanie_initialized()
    start_date = datetime.fromisoformat(start_date_iso).date()
    end_date = datetime.fromisoformat(end_date_iso).date()
    logger.info("Celery export job %s started for user %s", job_id, user_id)
    filepath = asyncio.run(
        _run_export(user_id, start_date, end_date, format_type, filter_type, job_id)
    )
    if filepath:
        try:
            os.remove(filepath)
        except OSError:
            logger.warning("Could not remove temporary export file %s", filepath)
    return filepath


# ── FastAPI in-process background helper ───────────────────────────────
async def process_export_async(
    user: User,
    start_date: date,
    end_date: date,
    format_type: str,
    filter_type: str,
    job_id: str,
) -> str | None:
    """In-process export; used by FastAPI BackgroundTasks only.

    Prefer ``process_export_job.delay(...)`` for durability.
    """
    filepath = await _run_export(
        str(user.id), start_date, end_date, format_type, filter_type, job_id
    )
    if filepath:
        try:
            os.remove(filepath)
        except OSError:
            logger.warning("Could not remove temporary export file %s", filepath)
    return filepath
