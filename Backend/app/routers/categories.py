import re
from datetime import datetime, timezone
from typing import Any, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field

from app.core.mongo_utils import safe_aggregate
from app.models import Expense, ExpenseCategory, HiddenCategory, User
from app.utils.dependencies import get_current_user

router = APIRouter()


_COLOR = r"^#(?:[0-9A-Fa-f]{3}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$"


class CategoryCreate(BaseModel):
    name: str = Field(min_length=1, max_length=50)
    icon: str = Field(min_length=1, max_length=32)  # an emoji, or a built-in icon name
    color: str = Field(pattern=_COLOR)
    budget: Optional[float] = Field(default=None, ge=0)


class CategoryUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=1, max_length=50)
    icon: Optional[str] = Field(default=None, min_length=1, max_length=32)
    color: Optional[str] = Field(default=None, pattern=_COLOR)
    budget: Optional[float] = Field(default=None, ge=0)


class BudgetSet(BaseModel):
    budget: float = Field(ge=0)  # 0 removes the budget


def _serialize(category: ExpenseCategory, user: User) -> dict[str, Any]:
    data = category.model_dump(mode="json", by_alias=True)
    data["id"] = str(category.id)
    data["monthly_budget"] = user.category_budgets.get(str(category.id))
    return data


def _store_budget(user: User, category_id: Any, budget: float) -> None:
    """Budgets belong to the user, since default categories are shared by everyone."""
    if budget > 0:
        user.category_budgets[str(category_id)] = budget
    else:
        user.category_budgets.pop(str(category_id), None)


async def _get_visible_category(category_id: str, user: User) -> ExpenseCategory:
    category = await ExpenseCategory.get(category_id)
    if not category or not (category.is_default or category.user_id == user.id):
        raise HTTPException(status_code=404, detail="Category not found")
    return category


@router.get("", status_code=status.HTTP_200_OK)
async def get_categories(
    summary: bool = Query(False),
    current_user: User = Depends(get_current_user),
) -> Any:
    """The user's categories with budgets. ``summary=true`` adds this month's spending."""
    categories = await ExpenseCategory.find(
        {"$or": [{"is_default": True}, {"user_id": current_user.id}]}
    ).to_list()
    hidden = await HiddenCategory.find(HiddenCategory.user_id == current_user.id).to_list()
    hidden_ids = {h.category_id for h in hidden}
    result = [_serialize(c, current_user) for c in categories if c.id not in hidden_ids]

    if summary:
        now = datetime.now(timezone.utc)
        rows = await safe_aggregate(
            Expense.get_pymongo_collection(),
            [
                {"$match": {
                    "user_id": current_user.id,
                    "date": {"$gte": datetime(now.year, now.month, 1)},
                    "is_deleted": False,
                }},
                {"$group": {"_id": "$category_id", "total_spent": {"$sum": "$amount"}}},
            ],
        )
        spent = {str(row["_id"]): row["total_spent"] for row in rows}
        for item in result:
            item["spent_amount"] = spent.get(item["id"], 0.0)

    return result


@router.post("", status_code=status.HTTP_201_CREATED)
async def create_category(req: CategoryCreate, current_user: User = Depends(get_current_user)) -> Any:
    """Create a custom category. Names must be unique among the ones the user can see."""
    existing = await ExpenseCategory.find({
        "name": {"$regex": f"^{re.escape(req.name)}$", "$options": "i"},
        "$or": [{"is_default": True}, {"user_id": current_user.id}],
    }).to_list()
    if existing:
        hidden = await HiddenCategory.find(HiddenCategory.user_id == current_user.id).to_list()
        hidden_ids = {h.category_id for h in hidden}
        if any(not (e.is_default and e.id in hidden_ids) for e in existing):
            raise HTTPException(status_code=400, detail="Category with this name already exists")

    category = ExpenseCategory(
        user_id=current_user.id, name=req.name, icon=req.icon, color=req.color, is_default=False
    )
    await category.insert()
    if req.budget is not None:
        _store_budget(current_user, category.id, req.budget)
        await current_user.save()
    return _serialize(category, current_user)


@router.put("/{category_id}", status_code=status.HTTP_200_OK)
async def update_category(
    category_id: str, req: CategoryUpdate, current_user: User = Depends(get_current_user)
) -> Any:
    """Edit a custom category. Default categories only accept a budget."""
    category = await _get_visible_category(category_id, current_user)

    renames = req.model_dump(exclude_none=True, exclude={"budget"})
    if renames:
        if category.is_default:
            raise HTTPException(status_code=403, detail="Default categories can't be edited")
        for field, value in renames.items():
            setattr(category, field, value)
        await category.save()

    if req.budget is not None:
        _store_budget(current_user, category.id, req.budget)
        await current_user.save()
    return _serialize(category, current_user)


@router.delete("/{category_id}", status_code=status.HTTP_200_OK)
async def delete_category(category_id: str, current_user: User = Depends(get_current_user)) -> Any:
    """Hide a default category, or delete a custom one and move its expenses to Other."""
    category = await _get_visible_category(category_id, current_user)
    current_user.category_budgets.pop(str(category.id), None)
    await current_user.save()

    if category.is_default:
        already_hidden = await HiddenCategory.find_one(
            HiddenCategory.user_id == current_user.id,
            HiddenCategory.category_id == category.id,
        )
        if not already_hidden:
            await HiddenCategory(user_id=current_user.id, category_id=category.id).insert()
        return {"message": "Default category hidden"}

    other = await ExpenseCategory.find_one(
        ExpenseCategory.name == "Other", ExpenseCategory.is_default == True  # noqa: E712
    )
    if other:
        await Expense.find(Expense.category_id == category.id).update(
            {"$set": {"category_id": other.id}}
        )
    await category.delete()
    return {"message": "Category deleted and expenses reassigned"}


@router.put("/{category_id}/budget", status_code=status.HTTP_200_OK)
async def set_budget(
    category_id: str, req: BudgetSet, current_user: User = Depends(get_current_user)
) -> Any:
    """Set a category's monthly budget. Works on default categories too."""
    category = await _get_visible_category(category_id, current_user)
    _store_budget(current_user, category.id, req.budget)
    await current_user.save()
    return _serialize(category, current_user)
