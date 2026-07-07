"""
Background export jobs.

After the Celery → QStash migration there is one entry point:

* :func:`process_export` — async coroutine called directly by the
  ``/internal/tasks/process_export_job`` route when QStash delivers a
  scheduled HTTP request. Same business logic as before, no broker, no
  prefork wrappers.

The router (``app/routers/export.py``) calls ``publish_task(...)`` to
enqueue work, which QStash turns into an HTTP POST to our internal route.
"""
from __future__ import annotations

import logging
import os
import traceback
from datetime import date, datetime

from beanie import PydanticObjectId

from app.models.user import User
from app.services.email_export_service import EmailExportService
from app.services.export_service import ExportService

logger = logging.getLogger(__name__)


async def process_export(
    user_id: str,
    start_date_iso: str,
    end_date_iso: str,
    format_type: str,
    filter_type: str,
    job_id: str,
) -> str | None:
    """Run an export + email. Returns the generated filepath on success.

    This is the function the QStash internal route invokes. It contains
    the exact same business logic the Celery task used to wrap.
    """
    start_date = datetime.fromisoformat(start_date_iso).date()
    end_date = datetime.fromisoformat(end_date_iso).date()
    logger.info("Export job %s started for user %s", job_id, user_id)

    filepath: str | None = None
    try:
        try:
            user = await User.get(PydanticObjectId(user_id))
        except Exception as exc:
            logger.exception(
                "Export job %s: could not load user %s: %s", job_id, user_id, exc
            )
            return None

        if user is None:
            logger.error("Export job %s: user %s not found.", job_id, user_id)
            return None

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
    except Exception as exc:
        logger.exception(
            "Export job %s failed: %s\n%s",
            job_id,
            exc,
            traceback.format_exc(),
        )
        # Best-effort failure email so the user knows.
        try:
            await EmailExportService.send_export_failure_email(
                user_email=user.email, job_id=job_id
            )
        except Exception:  # pragma: no cover
            logger.exception(
                "Could not send failure email for job %s", job_id
            )
        raise
    finally:
        if filepath:
            try:
                os.remove(filepath)
            except OSError:
                logger.warning(
                    "Could not remove temporary export file %s", filepath
                )

    return filepath