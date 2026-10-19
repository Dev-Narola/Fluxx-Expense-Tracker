import asyncio
import secrets
import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from app.core.redis import get_redis
from app.core.config import settings

class OTPService:
    @staticmethod
    def _get_key(purpose: str, identifier: str) -> str:
        return f"otp:{purpose}:{identifier}"

    @classmethod
    async def generate_otp(cls, purpose: str, identifier: str, length: int = 6) -> str:
        """Generate a random numeric OTP, store it in Redis, send via email, and return it."""
        otp = ''.join(secrets.choice('0123456789') for _ in range(length))
        redis = await get_redis()

        key = cls._get_key(purpose, identifier)
        # Store OTP with TTL (e.g., 10 minutes)
        await redis.setex(key, settings.OTP_EXPIRE_MINUTES * 60, otp)

        # Send OTP via email
        await cls._send_otp_email(identifier, otp, purpose)

        return otp

    @classmethod
    async def _send_otp_email(cls, email: str, otp: str, purpose: str) -> None:
        """Send OTP via email."""
        if not settings.SMTP_USERNAME or not settings.SMTP_PASSWORD:
            # For development, just print OTP
            print(f"OTP for {purpose} to {email}: {otp}")
            return

        msg = MIMEMultipart()
        msg['From'] = settings.EMAIL_FROM
        msg['To'] = email
        msg['Subject'] = f"Your OTP for {purpose.replace('_', ' ').title()}"

        body = f"""
        Your OTP for {purpose.replace('_', ' ').title()} is: {otp}

        This OTP will expire in {settings.OTP_EXPIRE_MINUTES} minutes.

        If you did not request this, please ignore this email.
        """
        msg.attach(MIMEText(body, 'plain'))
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
    async def verify_otp(cls, purpose: str, identifier: str, otp: str, invalidate: bool = True) -> bool:
        """Verify an OTP against Redis, optionally invalidating it on success."""
        redis = await get_redis()
        key = cls._get_key(purpose, identifier)
        
        stored_otp = await redis.get(key)
        if stored_otp is None:
            return False

        stored_otp_str = stored_otp.decode("utf-8") if isinstance(stored_otp, bytes) else stored_otp
        if stored_otp_str == otp:
            if invalidate:
                await redis.delete(key)
            return True
        return False

    @classmethod
    async def clear_otp(cls, purpose: str, identifier: str) -> None:
        """Manually clear an OTP from Redis."""
        redis = await get_redis()
        key = cls._get_key(purpose, identifier)
        await redis.delete(key)
