from datetime import datetime, timedelta, timezone
from typing import Annotated, Any, List, Optional

from beanie import PydanticObjectId
from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field, model_validator

from app.models import Subscription, SubscriptionCycle, SubscriptionStatus, User
from app.services.wallet_service import WalletService
from app.utils.dates import advance_billing, start_of_day
from app.utils.dependencies import get_current_user

router = APIRouter()

# Trials aren't billed yet, so they don't count towards the monthly burn.
_BILLABLE = [SubscriptionStatus.ACTIVE]
_UPCOMING = [SubscriptionStatus.ACTIVE, SubscriptionStatus.TRIAL]

ReminderDay = Annotated[int, Field(ge=1, le=60)]


class SubscriptionCreate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    amount: float = Field(gt=0)
    cycle: SubscriptionCycle
    cycle_days: Optional[int] = Field(default=None, ge=1, le=3650)
    start_date: datetime
    next_billing_date: Optional[datetime] = None  # auto-calculated unless the user sets it
    category_id: Optional[PydanticObjectId] = None
    auto_deduct: bool = True
    wallet_id: Optional[PydanticObjectId] = None  # the default wallet when not given
    reminder_days: List[ReminderDay] = Field(default=[7, 3, 1], max_length=10)
    is_trial: bool = False
    trial_end_date: Optional[datetime] = None
    notes: Optional[str] = Field(default=None, max_length=500)

    @model_validator(mode="after")
    def _check_rules(self) -> "SubscriptionCreate":
        if self.cycle == SubscriptionCycle.CUSTOM and not self.cycle_days:
            raise ValueError("cycle_days is required for a custom cycle")
        if self.is_trial and not self.trial_end_date:
            raise ValueError("trial_end_date is required for a trial")
        return self


class SubscriptionUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=1, max_length=100)
    amount: Optional[float] = Field(default=None, gt=0)
    cycle: Optional[SubscriptionCycle] = None
    cycle_days: Optional[int] = Field(default=None, ge=1, le=3650)
    start_date: Optional[datetime] = None
    next_billing_date: Optional[datetime] = None
    category_id: Optional[PydanticObjectId] = None
    auto_deduct: Optional[bool] = None
    wallet_id: Optional[PydanticObjectId] = None
    reminder_days: Optional[List[ReminderDay]] = Field(default=None, max_length=10)
    is_trial: Optional[bool] = None
    trial_end_date: Optional[datetime] = None
    notes: Optional[str] = Field(default=None, max_length=500)


class StatusChange(BaseModel):
    status: SubscriptionStatus


def calculate_next_billing_date(
    start_date: datetime, cycle: SubscriptionCycle, cycle_days: Optional[int] = None
) -> datetime:
    """The first billing date from today onward."""
    today = datetime.now(timezone.utc).date()
    next_billing = start_date
    while next_billing.date() < today:
        next_billing = advance_billing(next_billing, cycle, cycle_days)
    return next_billing


async def _get_own_subscription(sub_id: str, user: User) -> Subscription:
    sub = await Subscription.get(sub_id)
    if not sub or sub.user_id != user.id:
        raise HTTPException(status_code=404, detail="Subscription not found")
    return sub


async def _due_within_a_week(user: User) -> List[Subscription]:
    today = start_of_day(datetime.now(timezone.utc))
    return await Subscription.find({
        "user_id": user.id,
        "status": {"$in": _UPCOMING},
        "next_billing_date": {"$gte": today, "$lt": today + timedelta(days=8)},
    }).sort("next_billing_date").to_list()


@router.get("/", status_code=status.HTTP_200_OK)
async def list_subscriptions(current_user: User = Depends(get_current_user)) -> Any:
    return await Subscription.find(
        Subscription.user_id == current_user.id
    ).sort("next_billing_date").to_list()


@router.post("/", status_code=status.HTTP_201_CREATED)
async def create_subscription(
    req: SubscriptionCreate, current_user: User = Depends(get_current_user)
) -> Any:
    """Create a subscription. A trial's first bill falls on the day the trial ends."""
    if req.is_trial:
        next_billing = req.trial_end_date
    else:
        next_billing = req.next_billing_date or calculate_next_billing_date(
            req.start_date, req.cycle, req.cycle_days
        )
    sub = Subscription(
        user_id=current_user.id,
        name=req.name,
        amount=req.amount,
        cycle=req.cycle,
        cycle_days=req.cycle_days,
        start_date=req.start_date,
        next_billing_date=next_billing,
        category_id=req.category_id,
        auto_deduct=req.auto_deduct,
        wallet_id=(await WalletService.resolve_wallet(current_user.id, req.wallet_id)).id
        if req.wallet_id
        else None,
        reminder_days=req.reminder_days,
        is_trial=req.is_trial,
        trial_end_date=req.trial_end_date if req.is_trial else None,
        notes=req.notes,
        status=SubscriptionStatus.TRIAL if req.is_trial else SubscriptionStatus.ACTIVE,
    )
    await sub.insert()
    return sub


@router.get("/upcoming", status_code=status.HTTP_200_OK)
async def upcoming_subscriptions(current_user: User = Depends(get_current_user)) -> Any:
    """Subscriptions due within the next 7 days."""
    return await _due_within_a_week(current_user)


@router.get("/summary", status_code=status.HTTP_200_OK)
async def subscription_summary(current_user: User = Depends(get_current_user)) -> Any:
    """Monthly burn, yearly projection, what's due this week and the priciest one."""
    subs = await Subscription.find(
        {"user_id": current_user.id, "status": {"$in": _BILLABLE}}
    ).to_list()
    monthly_burn = sum(s.monthly_cost for s in subs)
    priciest = max(subs, key=lambda s: s.monthly_cost, default=None)

    return {
        "active_count": len(subs),
        "monthly_burn": round(monthly_burn, 2),
        "annual_projection": round(monthly_burn * 12, 2),
        "most_expensive": priciest and {
            "id": str(priciest.id),
            "name": priciest.name,
            "amount": priciest.amount,
            "cycle": priciest.cycle.value,
            "monthly_cost": round(priciest.monthly_cost, 2),
        },
        "due_this_week": await _due_within_a_week(current_user),
    }


@router.get("/{sub_id}", status_code=status.HTTP_200_OK)
async def get_subscription(sub_id: str, current_user: User = Depends(get_current_user)) -> Any:
    return await _get_own_subscription(sub_id, current_user)


@router.put("/{sub_id}", status_code=status.HTTP_200_OK)
async def update_subscription(
    sub_id: str, req: SubscriptionUpdate, current_user: User = Depends(get_current_user)
) -> Any:
    sub = await _get_own_subscription(sub_id, current_user)

    changes = req.model_dump(exclude_none=True)
    new_wallet = changes.pop("wallet_id", None)
    for field, value in changes.items():
        setattr(sub, field, value)
    if new_wallet:
        sub.wallet_id = (await WalletService.resolve_wallet(current_user.id, new_wallet)).id

    if sub.cycle == SubscriptionCycle.CUSTOM and not sub.cycle_days:
        raise HTTPException(status_code=422, detail="cycle_days is required for a custom cycle")
    if sub.is_trial and not sub.trial_end_date:
        raise HTTPException(status_code=422, detail="trial_end_date is required for a trial")

    if req.is_trial:
        sub.status = SubscriptionStatus.TRIAL
    if sub.is_trial:
        sub.next_billing_date = sub.trial_end_date
    elif req.next_billing_date is None and (req.start_date or req.cycle or req.cycle_days):
        sub.next_billing_date = calculate_next_billing_date(sub.start_date, sub.cycle, sub.cycle_days)
    if req.is_trial is False:
        sub.trial_end_date = None
        if sub.status == SubscriptionStatus.TRIAL:
            sub.status = SubscriptionStatus.ACTIVE

    sub.updated_at = datetime.now(timezone.utc)
    await sub.save()
    return sub


@router.delete("/{sub_id}", status_code=status.HTTP_200_OK)
async def delete_subscription(sub_id: str, current_user: User = Depends(get_current_user)) -> Any:
    sub = await _get_own_subscription(sub_id, current_user)
    await sub.delete()
    return {"message": "Subscription deleted"}


@router.patch("/{sub_id}/status", status_code=status.HTTP_200_OK)
async def change_status(
    sub_id: str, req: StatusChange, current_user: User = Depends(get_current_user)
) -> Any:
    sub = await _get_own_subscription(sub_id, current_user)
    sub.status = req.status
    sub.updated_at = datetime.now(timezone.utc)
    await sub.save()
    return sub
