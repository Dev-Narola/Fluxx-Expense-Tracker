import logging

logger = logging.getLogger(__name__)

class FCMService:
    """
    Stubbed Firebase Cloud Messaging service.
    In production, this would use the `firebase-admin` SDK
    to send push notifications to the user's registered device tokens.
    """

    @staticmethod
    async def send_notification(user_id: str, title: str, body: str, data: dict | None = None):
        """Simulates sending a push notification."""
        logger.info(
            f"[FCM STUB] Sending notification to user={user_id} | "
            f"title='{title}' | body='{body}' | data={data}"
        )
        # In production:
        # from firebase_admin import messaging
        # message = messaging.Message(
        #     notification=messaging.Notification(title=title, body=body),
        #     data=data or {},
        #     token=device_token,
        # )
        # messaging.send(message)
        return {"status": "sent", "user_id": user_id, "title": title}
