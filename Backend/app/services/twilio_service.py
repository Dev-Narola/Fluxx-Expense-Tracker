from datetime import datetime

from app.core.config import settings


class TwilioService:
    @staticmethod
    async def send_sms(phone: str, message: str) -> dict:
        """
        Best-effort SMS dispatch.
        If Twilio credentials are missing, keep the interaction visible in logs
        without failing the main borrow/lend flow.
        """
        if not (
            settings.TWILIO_ACCOUNT_SID
            and settings.TWILIO_AUTH_TOKEN
            and settings.TWILIO_PHONE_NUMBER
        ):
            return {
                "sent_at": datetime.utcnow(),
                "status": "pending",
                "twilio_sid": None,
                "message_preview": message[:80],
            }

        try:
            from twilio.rest import Client

            client = Client(
                settings.TWILIO_ACCOUNT_SID,
                settings.TWILIO_AUTH_TOKEN,
            )
            sms = client.messages.create(
                body=message,
                from_=settings.TWILIO_PHONE_NUMBER,
                to=phone,
            )
            return {
                "sent_at": datetime.utcnow(),
                "status": "sent",
                "twilio_sid": sms.sid,
                "message_preview": message[:80],
            }
        except Exception:
            return {
                "sent_at": datetime.utcnow(),
                "status": "failed",
                "twilio_sid": None,
                "message_preview": message[:80],
            }
