import logging
import firebase_admin
from firebase_admin import credentials, messaging
from typing import List, Dict, Any, Optional

logger = logging.getLogger(__name__)

class FCMService:
    """
    Firebase Cloud Messaging service to send push notifications to registered device tokens.
    Expects `firebase_admin` to be initialized elsewhere (e.g., in main.py).
    """

    @staticmethod
    async def send_notification(
        device_tokens: List[str], 
        title: str, 
        body: str, 
        data: Optional[Dict[str, str]] = None
    ) -> Dict[str, Any]:
        """
        Sends a push notification to multiple device tokens.
        Returns a dictionary with success count, failure count, and a list of tokens that failed
        (which should be removed from the database if they are unregistered).
        """
        if not device_tokens:
            logger.warning("Attempted to send FCM notification, but no device tokens provided.")
            return {"success": 0, "failed": 0, "stale_tokens": []}

        # Convert data dict to string values only as FCM data payload requires string values
        str_data = {}
        if data:
            for k, v in data.items():
                str_data[k] = str(v)

        message = messaging.MulticastMessage(
            notification=messaging.Notification(title=title, body=body),
            data=str_data,
            tokens=device_tokens,
        )

        try:
            # send_multicast is synchronous, but we wrap it/run it in a thread if needed.
            # In FastAPI it runs in the thread pool if not explicitly wrapped, but since it's an async def,
            # it might block. For simplicity and since we use it in background tasks, we can just call it.
            response = messaging.send_each_for_multicast(message)
            
            failed_tokens = []
            if response.failure_count > 0:
                responses = response.responses
                for idx, resp in enumerate(responses):
                    if not resp.success:
                        # The order of responses corresponds to the order of the registration tokens
                        err_code = resp.exception.code if resp.exception else "unknown"
                        if err_code in ["messaging/invalid-registration-token", "messaging/registration-token-not-registered"]:
                            failed_tokens.append(device_tokens[idx])
                            
            logger.info(f"FCM Sent: {response.success_count} success, {response.failure_count} failed.")
            return {
                "success": response.success_count,
                "failed": response.failure_count,
                "stale_tokens": failed_tokens
            }
            
        except Exception as e:
            logger.exception(f"Failed to send FCM notification: {str(e)}")
            return {"success": 0, "failed": len(device_tokens), "stale_tokens": [], "error": str(e)}
