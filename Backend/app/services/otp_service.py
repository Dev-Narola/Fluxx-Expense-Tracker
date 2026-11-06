import asyncio
import logging
import secrets
import smtplib
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText

from fastapi import HTTPException

from app.core.config import settings
from app.core.redis import get_redis

logger = logging.getLogger(__name__)

# After this many wrong guesses the code stops working, so a 6-digit OTP can't be
# brute forced from many IPs (the per-IP rate limit alone wouldn't stop that).
_MAX_OTP_ATTEMPTS = 5


class OTPService:
    @staticmethod
    def _get_key(purpose: str, identifier: str) -> str:
        return f"otp:{purpose}:{identifier}"

    @staticmethod
    def _attempts_key(purpose: str, identifier: str) -> str:
        return f"otp_attempts:{purpose}:{identifier}"

    @classmethod
    async def generate_otp(cls, purpose: str, identifier: str, length: int = 6) -> str:
        """Generate a random numeric OTP, store it in Redis and email it."""
        otp = "".join(secrets.choice("0123456789") for _ in range(length))
        redis = await get_redis()
        await redis.setex(cls._get_key(purpose, identifier), settings.OTP_EXPIRE_MINUTES * 60, otp)
        await redis.delete(cls._attempts_key(purpose, identifier))
        try:
            await cls._send_otp_email(identifier, otp, purpose)
        except OSError as exc:  # SMTP errors and timeouts are all OSError
            logger.exception("Could not send %s email", purpose)
            raise HTTPException(
                status_code=502, detail="We couldn't send the email. Please try again shortly."
            ) from exc
        return otp

    @classmethod
    async def _send_otp_email(cls, email: str, otp: str, purpose: str) -> None:
        if not settings.SMTP_USERNAME or not settings.SMTP_PASSWORD:
            if settings.DEBUG:  # local dev only: OTPs must never reach production logs
                print(f"OTP for {purpose} to {email}: {otp}")
            else:
                logger.error("SMTP not configured: OTP email for %s was not sent", purpose)
            return

        title = purpose.replace("_", " ").title()
        msg = MIMEMultipart()
        msg["From"] = settings.EMAIL_FROM
        msg["To"] = email
        msg["Subject"] = f"Your OTP for {title}"
        msg.attach(MIMEText(
            f"Your OTP for {title} is: {otp}\n\n"
            f"This OTP will expire in {settings.OTP_EXPIRE_MINUTES} minutes.\n\n"
            "If you did not request this, please ignore this email.",
            "plain",
        ))
        # Blocking SMTP runs in a thread so it can't stall the event loop.
        await asyncio.to_thread(cls._smtp_send, email, msg.as_string())

    @staticmethod
    def _smtp_send(to: str, raw: str) -> None:
        server = smtplib.SMTP(settings.SMTP_SERVER, settings.SMTP_PORT, timeout=20)
        try:
            server.starttls()
            server.login(settings.SMTP_USERNAME, settings.SMTP_PASSWORD)
            server.sendmail(settings.EMAIL_FROM, to, raw)
        finally:
            server.quit()

    @classmethod
    async def verify_otp(cls, purpose: str, identifier: str, otp: str) -> bool:
        """True for the right code, which is then used up. Wrong guesses are counted."""
        redis = await get_redis()
        key = cls._get_key(purpose, identifier)
        attempts_key = cls._attempts_key(purpose, identifier)

        stored = await redis.get(key)
        if stored is None:
            return False
        stored = stored.decode("utf-8") if isinstance(stored, bytes) else str(stored)

        if secrets.compare_digest(stored, otp):
            await redis.delete(key, attempts_key)
            return True

        attempts = int(await redis.get(attempts_key) or 0) + 1
        if attempts >= _MAX_OTP_ATTEMPTS:
            await redis.delete(key, attempts_key)
        else:
            await redis.setex(attempts_key, settings.OTP_EXPIRE_MINUTES * 60, str(attempts))
        return False
