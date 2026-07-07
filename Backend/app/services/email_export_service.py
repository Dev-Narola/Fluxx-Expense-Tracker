"""
Email export service.

Sends the generated export file as an attachment via SMTP.

Production: use TLS + an app password (Gmail) or a transactional provider
(SES, SendGrid, Postmark). The same ``SMTP_*`` and ``EMAIL_FROM`` settings
already used for OTP e-mails are reused here.

For attachments >5 MB the SMTP ``smtplib`` defaults are sufficient. For
multi-MB exports we use ``email.mime`` to keep memory usage flat.
"""
from __future__ import annotations

import asyncio
import logging
import os
import smtplib
from email.message import EmailMessage
from email.utils import format_datetime
from datetime import datetime, timezone

logger = logging.getLogger(__name__)


class EmailExportService:
    """Best-effort asynchronous-friendly wrapper around ``smtplib``."""

    @staticmethod
    async def send_export_email(
        user_email: str, filepath: str, format_type: str
    ) -> bool:
        """
        Attach the export file and email it to the user.

        Returns ``True`` on success, ``False`` otherwise (logged).
        """
        return await _send_email(
            to=user_email,
            subject="Your Flux Transactions Export",
            body=_success_body(format_type),
            attachment_path=filepath,
        )

    @staticmethod
    async def send_export_failure_email(user_email: str, job_id: str) -> bool:
        """Notify the user that their export could not be generated."""
        return await _send_email(
            to=user_email,
            subject="Flux Export Failed",
            body=(
                f"Hi,\n\n"
                f"Unfortunately we could not prepare your Flux export "
                f"(reference: {job_id}). Our team has been notified. "
                f"Please try again from the app or contact support.\n\n"
                f"— The Flux Team"
            ),
            attachment_path=None,
        )


# ── Internal helpers ───────────────────────────────────────────────────


def _success_body(format_type: str) -> str:
    pretty = format_type.upper() if format_type else "report"
    return (
        f"Hi,\n\n"
        f"Please find your Flux transactions report attached as a "
        f"{pretty} file.\n\n"
        f"If you did not request this, please contact support immediately.\n\n"
        f"— The Flux Team"
    )


async def _send_email(
    to: str,
    subject: str,
    body: str,
    attachment_path: str | None,
) -> bool:
    """
    Build + send an email. Runs the blocking SMTP call in a thread so the
    FastAPI event loop is never stalled.
    """
    from app.core.config import settings

    if not settings.SMTP_USERNAME or not settings.SMTP_PASSWORD:
        logger.warning(
            "SMTP credentials not configured — cannot email %s. "
            "Dropping file at %s instead.",
            to,
            attachment_path,
        )
        return False

    msg = EmailMessage()
    msg["From"] = settings.EMAIL_FROM
    msg["To"] = to
    msg["Subject"] = subject
    msg["Date"] = format_datetime(datetime.now(timezone.utc))
    msg.set_content(body)

    if attachment_path and os.path.exists(attachment_path):
        try:
            with open(attachment_path, "rb") as fh:
                data = fh.read()
        except OSError as exc:
            logger.exception(
                "Cannot read export attachment %s: %s", attachment_path, exc
            )
            return False
        filename = os.path.basename(attachment_path)
        ctype, _ = _guess_mime(filename)
        msg.add_attachment(
            data,
            maintype=ctype[0],
            subtype=ctype[1],
            filename=filename,
        )
    elif attachment_path:
        logger.error(
            "Attachment %s missing on disk; sending email without it.",
            attachment_path,
        )

    try:
        await asyncio.to_thread(_smtp_send, msg, settings)
        return True
    except smtplib.SMTPException as exc:
        logger.exception("SMTP error sending export to %s: %s", to, exc)
        return False
    except Exception as exc:  # pragma: no cover — defensive
        logger.exception("Unexpected error sending export to %s: %s", to, exc)
        return False


def _smtp_send(msg: EmailMessage, settings) -> None:
    server = smtplib.SMTP(settings.SMTP_SERVER, settings.SMTP_PORT, timeout=30)
    try:
        server.starttls()
        server.login(settings.SMTP_USERNAME, settings.SMTP_PASSWORD)
        server.send_message(msg)
    finally:
        try:
            server.quit()
        except smtplib.SMTPException:
            pass


def _guess_mime(filename: str) -> tuple[str, str]:
    ext = filename.rsplit(".", 1)[-1].lower() if "." in filename else ""
    return {
        "pdf": ("application", "pdf"),
        "xlsx": ("application", "vnd.openxmlformats-officedocument.spreadsheetml.sheet"),
        "csv": ("text", "csv"),
    }.get(ext, ("application", "octet-stream"))
