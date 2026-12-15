"""Flux Pro: the plan, this month's allowances, and checking Google Play purchases."""
from __future__ import annotations

from datetime import datetime
from typing import Any, Optional

from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel, Field

from app.core.config import settings
from app.core.limiter import limiter
from app.models.user import User
from app.services import plan_service
from app.services.audit_service import record_audit
from app.services.play_billing_service import PlayBillingError, entitlement, fetch_subscription, token_hash
from app.utils.dependencies import get_current_user

router = APIRouter()


class GooglePurchase(BaseModel):
    product_id: str = Field(min_length=1, max_length=100)
    purchase_token: str = Field(min_length=10, max_length=4096)


async def _apply_google(user: User, purchase_token: str) -> Optional[datetime]:
    until, product = entitlement(await fetch_subscription(purchase_token))
    user.pro_until = until
    user.pro_product_id = product
    user.pro_purchase_token = purchase_token
    user.pro_token_hash = token_hash(purchase_token)
    await user.save()
    return until


def _status(user: User) -> dict:
    return {**plan_service.summary(user), "products": settings.pro_product_ids}


@router.get("/status")
async def billing_status(current_user: User = Depends(get_current_user)) -> Any:
    """Pro or not, until when, and what's left of this month's free allowances."""
    if current_user.pro_purchase_token and current_user.pro_until and not plan_service.is_pro(current_user):
        # A renewal moves the expiry forward at Google; look again once ours has passed.
        try:
            await _apply_google(current_user, current_user.pro_purchase_token)
        except PlayBillingError:
            pass
    return _status(current_user)


@router.post("/google/verify")
@limiter.limit("20/minute")
async def verify_google_purchase(
    request: Request,
    body: GooglePurchase,
    current_user: User = Depends(get_current_user),
) -> Any:
    """The app calls this after a Play purchase (and on restore). Pro only if Google agrees."""
    if body.product_id not in settings.pro_product_ids:
        raise HTTPException(status_code=422, detail="Unknown product.")
    owner = await User.find_one({"pro_token_hash": token_hash(body.purchase_token), "_id": {"$ne": current_user.id}})
    if owner:
        raise HTTPException(
            status_code=409,
            detail="This purchase belongs to another Flux account. Sign in to that account to use it.",
        )
    try:
        until = await _apply_google(current_user, body.purchase_token)
    except PlayBillingError as exc:
        raise HTTPException(status_code=502, detail=str(exc)) from exc
    if until is None:
        raise HTTPException(status_code=402, detail="This subscription isn't active.")
    await record_audit(request, current_user.id, "billing.pro", product=body.product_id)
    return _status(current_user)
