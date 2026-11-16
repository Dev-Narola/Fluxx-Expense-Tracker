import asyncio
import logging
from typing import Any, Dict, List, Optional

from firebase_admin import exceptions, messaging

logger = logging.getLogger(__name__)

# FCM says these tokens will never work again, so we stop sending to them.
_DEAD_TOKEN_ERRORS = (
    messaging.UnregisteredError,
    messaging.SenderIdMismatchError,
    exceptions.InvalidArgumentError,
)


class FCMService:
    """Send pushes to device tokens. Firebase Admin is initialised in main.py."""

    @staticmethod
    async def send_notification(
        device_tokens: List[str],
        title: str,
        body: str,
        data: Optional[Dict[str, Any]] = None,
    ) -> Dict[str, Any]:
        """Returns success and failure counts, plus the tokens that are no longer valid."""
        if not device_tokens:
            return {"success": 0, "failed": 0, "stale_tokens": []}

        message = messaging.MulticastMessage(
            notification=messaging.Notification(title=title, body=body),
            data={k: str(v) for k, v in (data or {}).items()},  # FCM data values must be strings
            tokens=device_tokens,
        )

        try:
            # Blocking network call: keep it off the event loop.
            response = await asyncio.to_thread(messaging.send_each_for_multicast, message)
        except Exception as exc:
            logger.exception("FCM send failed")
            return {"success": 0, "failed": len(device_tokens), "stale_tokens": [], "error": str(exc)}

        stale = [
            token
            for token, result in zip(device_tokens, response.responses)
            if not result.success and isinstance(result.exception, _DEAD_TOKEN_ERRORS)
        ]
        logger.info("FCM sent: %d ok, %d failed", response.success_count, response.failure_count)
        return {
            "success": response.success_count,
            "failed": response.failure_count,
            "stale_tokens": stale,
        }
