"""Callbacks from outside services."""
import logging
from typing import Any

from fastapi import APIRouter, BackgroundTasks, HTTPException, Request

from app.services import plan_service
from app.background.notification_tasks import schedule_notification
from app.core.config import settings
from app.core.limiter import limiter
from app.models.contact import Contact
from app.models.ledger_entry import LedgerEntry
from app.models.user import User
from app.services.twilio_service import status_callback_url

logger = logging.getLogger(__name__)
router = APIRouter(tags=["Webhooks"])

# Twilio's message states that settle what happened to an SMS.
_FINAL_STATUS = {"delivered": "delivered", "undelivered": "failed", "failed": "failed"}


def _from_twilio(request: Request, params: dict[str, Any]) -> bool:
    from twilio.request_validator import RequestValidator

    signature = request.headers.get("X-Twilio-Signature", "")
    if not settings.TWILIO_AUTH_TOKEN or not signature:
        return False
    # The URL Twilio signed is the one we gave it, not the proxy's internal address.
    return RequestValidator(settings.TWILIO_AUTH_TOKEN).validate(status_callback_url(), params, signature)


@router.post("/v1/webhooks/twilio/sms-status")
@limiter.exempt
async def twilio_sms_status(request: Request, background_tasks: BackgroundTasks) -> Any:
    """Record whether a borrow/lend SMS reached the phone, and say so if it didn't."""
    params = dict((await request.form()).items())
    if not _from_twilio(request, params):
        raise HTTPException(status_code=403, detail="Invalid signature")

    sid = params.get("MessageSid")
    status = _FINAL_STATUS.get(str(params.get("MessageStatus", "")))
    if not sid or not status:
        return {"ok": True}

    entry = await LedgerEntry.find_one({"sms_log.twilio_sid": sid})
    if not entry:
        return {"ok": True}
    previous = next((log.status for log in entry.sms_log if log.twilio_sid == sid), None)
    if previous == status:
        return {"ok": True}  # Twilio retries; tell the user once
    await LedgerEntry.get_pymongo_collection().update_one(
        {"_id": entry.id, "sms_log.twilio_sid": sid}, {"$set": {"sms_log.$.status": status}}
    )

    if status == "failed":
        logger.warning("SMS %s not delivered (Twilio error %s)", sid, params.get("ErrorCode"))
        user = await User.get(entry.user_id)
        contact = await Contact.get(entry.contact_id)
        await plan_service.give_back(entry.user_id, "sms")
        if user and contact:
            schedule_notification(
                background_tasks, user=user, type="sms_failed", title="SMS not delivered",
                body=f"The phone network didn't deliver the SMS to {contact.name}. "
                "Open the entry and send it from your phone.",
                payload={"contact_id": str(contact.id), "entry_id": str(entry.id)},
            )
    return {"ok": True}
