from fastapi import APIRouter, HTTPException, status, Depends
from typing import Any, List, Optional
from pydantic import BaseModel
from datetime import datetime, timedelta, timezone
from dateutil.relativedelta import relativedelta
from beanie import PydanticObjectId

from app.models.subscription import Subscription, SubscriptionCycle, SubscriptionStatus

from app.models.user import User
from app.utils.dependencies import get_current_user

router = APIRouter()


class SubscriptionCreate(BaseModel):
    name: str
    amount: float
    cycle: SubscriptionCycle
    cycle_days: Optional[int] = None
    start_date: datetime
    category_id: Optional[str] = None
    auto_deduct: bool = True
    reminder_days: List[int] = [3, 1]  # days before billing
    is_trial: bool = False
    trial_end_date: Optional[datetime] = None
    notes: Optional[str] = None


class SubscriptionUpdate(BaseModel):
    name: Optional[str] = None
    amount: Optional[float] = None
    cycle: Optional[SubscriptionCycle] = None
    cycle_days: Optional[int] = None
    start_date: Optional[datetime] = None
    category_id: Optional[str] = None
    auto_deduct: Optional[bool] = None
    reminder_days: Optional[List[int]] = None
    notes: Optional[str] = None


class StatusChange(BaseModel):
    status: SubscriptionStatus


# ── Helpers ──────────────────────────────────────────────────────────

def _advance_billing_date(current: datetime, cycle: SubscriptionCycle, cycle_days: Optional[int] = None) -> datetime:
    """Advance the billing date by one cycle period."""
    if cycle == SubscriptionCycle.WEEKLY:
        return current + timedelta(weeks=1)
    elif cycle == SubscriptionCycle.MONTHLY:
        return current + relativedelta(months=1)
    elif cycle == SubscriptionCycle.YEARLY:
        return current + relativedelta(years=1)
    elif cycle == SubscriptionCycle.CUSTOM and cycle_days:
        return current + timedelta(days=cycle_days)
    return current + relativedelta(months=1)


def calculate_next_billing_date(start_date: datetime, cycle: SubscriptionCycle, cycle_days: Optional[int] = None) -> datetime:
    """Calculate the next upcoming billing date from the start date."""
    now = datetime.now(timezone.utc)
    next_billing = start_date
    while next_billing.date() < now.date():
        next_billing = _advance_billing_date(next_billing, cycle, cycle_days)
    return next_billing

# ── CRUD ─────────────────────────────────────────────────────────────

@router.get("/", status_code=status.HTTP_200_OK)
async def list_subscriptions(current_user: User = Depends(get_current_user)) -> Any:
    subs = await Subscription.find(
        Subscription.user_id == current_user.id
    ).sort("next_billing_date").to_list()
    return subs


@router.post("/", status_code=status.HTTP_201_CREATED)
async def create_subscription(req: SubscriptionCreate, current_user: User = Depends(get_current_user)) -> Any:
    next_billing = calculate_next_billing_date(req.start_date, req.cycle, req.cycle_days)
    sub = Subscription(
        user_id=current_user.id,
        name=req.name,
        amount=req.amount,
        cycle=req.cycle,
        cycle_days=req.cycle_days,
        start_date=req.start_date,
        next_billing_date=next_billing,
        category_id=PydanticObjectId(req.category_id) if req.category_id else None,
        auto_deduct=req.auto_deduct,
        reminder_days=req.reminder_days,
        is_trial=req.is_trial,
        trial_end_date=req.trial_end_date,
        notes=req.notes,
        status=SubscriptionStatus.ACTIVE,
    )
    await sub.insert()
    return sub


@router.get("/upcoming", status_code=status.HTTP_200_OK)
async def upcoming_subscriptions(current_user: User = Depends(get_current_user)) -> Any:
    """Returns subscriptions due within the next 7 days."""
    now = datetime.now(timezone.utc)
    week_ahead = now + timedelta(days=7)
    subs = await Subscription.find(
        Subscription.user_id == current_user.id,
        Subscription.status == SubscriptionStatus.ACTIVE,
        Subscription.next_billing_date >= now,
        Subscription.next_billing_date <= week_ahead,
    ).sort("next_billing_date").to_list()
    return subs


@router.get("/summary", status_code=status.HTTP_200_OK)
async def subscription_summary(current_user: User = Depends(get_current_user)) -> Any:
    """Returns total monthly burn and annual projection."""
    subs = await Subscription.find(
        Subscription.user_id == current_user.id,
        Subscription.status == SubscriptionStatus.ACTIVE,
    ).to_list()

    monthly_burn = 0.0
    for s in subs:
        if s.cycle == SubscriptionCycle.WEEKLY:
            monthly_burn += s.amount * 4.33
        elif s.cycle == SubscriptionCycle.MONTHLY:
            monthly_burn += s.amount
        elif s.cycle == SubscriptionCycle.YEARLY:
            monthly_burn += s.amount / 12
        elif s.cycle == SubscriptionCycle.CUSTOM and s.cycle_days:
            monthly_burn += s.amount * 30.44 / s.cycle_days

    return {
        "active_count": len(subs),
        "monthly_burn": round(monthly_burn, 2),
        "annual_projection": round(monthly_burn * 12, 2),
    }


@router.get("/{sub_id}", status_code=status.HTTP_200_OK)
async def get_subscription(sub_id: str, current_user: User = Depends(get_current_user)) -> Any:
    sub = await Subscription.get(sub_id)
    if not sub or sub.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Subscription not found")
    return sub


@router.put("/{sub_id}", status_code=status.HTTP_200_OK)
async def update_subscription(sub_id: str, req: SubscriptionUpdate, current_user: User = Depends(get_current_user)) -> Any:
    sub = await Subscription.get(sub_id)
    if not sub or sub.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Subscription not found")

    for field, value in req.dict(exclude_none=True).items():
        if field == "category_id" and value:
            setattr(sub, field, PydanticObjectId(value))
        else:
            setattr(sub, field, value)

    # Recalculate next billing if start date changed
    if req.start_date:
        sub.next_billing_date = calculate_next_billing_date(req.start_date, sub.cycle, sub.cycle_days)
    elif req.cycle or req.cycle_days:
        sub.next_billing_date = calculate_next_billing_date(sub.start_date, sub.cycle, sub.cycle_days)

    await sub.save()
    return sub


@router.delete("/{sub_id}", status_code=status.HTTP_200_OK)
async def delete_subscription(sub_id: str, current_user: User = Depends(get_current_user)) -> Any:
    sub = await Subscription.get(sub_id)
    if not sub or sub.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Subscription not found")
    await sub.delete()
    return {"message": "Subscription deleted"}


@router.patch("/{sub_id}/status", status_code=status.HTTP_200_OK)
async def change_status(sub_id: str, req: StatusChange, current_user: User = Depends(get_current_user)) -> Any:
    sub = await Subscription.get(sub_id)
    if not sub or sub.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Subscription not found")

    sub.status = req.status
    await sub.save()
    return sub
