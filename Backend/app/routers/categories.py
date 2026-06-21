import re
from fastapi import APIRouter, Depends, HTTPException, status, Query
from typing import Any, List, Optional
from pydantic import BaseModel
from beanie import PydanticObjectId
from datetime import datetime, timezone

from app.core.mongo_utils import safe_aggregate
from app.models.expense_category import ExpenseCategory, HiddenCategory
from app.models.expense import Expense
from app.models.user import User
from app.utils.dependencies import get_current_user

router = APIRouter()

class CategoryCreate(BaseModel):
    name: str
    icon: str
    color: str
    budget: Optional[float] = None

class CategoryUpdate(BaseModel):
    name: Optional[str] = None
    icon: Optional[str] = None
    color: Optional[str] = None
    budget: Optional[float] = None

class BudgetSet(BaseModel):
    budget: float


@router.get("", status_code=status.HTTP_200_OK)
async def get_categories(
    summary: bool = Query(False),
    current_user: User = Depends(get_current_user)
) -> Any:
    # 1. Fetch categories (defaults OR user's own)
    categories = await ExpenseCategory.find(
        {"$or": [{"is_default": True}, {"user_id": current_user.id}]}
    ).to_list()

    # 2. Fetch hidden categories
    hidden_categories = await HiddenCategory.find(
        HiddenCategory.user_id == current_user.id
    ).to_list()
    hidden_ids = {hc.category_id for hc in hidden_categories}

    # 3. Filter out hidden defaults
    visible_categories = [cat for cat in categories if cat.id not in hidden_ids]

    if summary:
        now = datetime.now(timezone.utc)
        start_of_month = datetime(now.year, now.month, 1, tzinfo=timezone.utc)

        # Aggregate spending for the current month
        pipeline = [
            {
                "$match": {
                    "user_id": current_user.id,
                    "date": {"$gte": start_of_month},
                    "is_deleted": False
                }
            },
            {
                "$group": {
                    "_id": "$category_id",
                    "total_spent": {"$sum": "$amount"}
                }
            }
        ]
        # Direct Motor aggregation to bypass Beanie/Motor version incompatibility
        spending_stats = await safe_aggregate(Expense.get_pymongo_collection(), pipeline)
        spending_map = {str(item["_id"]): item["total_spent"] for item in spending_stats}

        # Transform to dict and inject spent_amount
        result = []
        for cat in visible_categories:
            # Use mode='json' to ensure PydanticObjectId is converted to string
            cat_dict = cat.model_dump(mode='json')
            cat_dict["spent_amount"] = spending_map.get(str(cat.id), 0.0)
            result.append(cat_dict)
        return result

    return visible_categories


@router.post("", status_code=status.HTTP_201_CREATED)
async def create_category(req: CategoryCreate, current_user: User = Depends(get_current_user)) -> Any:
    """Create a new user category, checking for duplicates safely."""
    escaped_name = re.escape(req.name)
    existing = await ExpenseCategory.find(
        {"name": {"$regex": f"^{escaped_name}$", "$options": "i"},
            "$or": [{"is_default": True}, {"user_id": current_user.id}]}
    ).to_list()

    # Allow creating if the only match is a hidden default category
    if existing:
        hidden = await HiddenCategory.find(
            HiddenCategory.user_id == current_user.id
        ).to_list()
        hidden_ids = {hc.category_id for hc in hidden}
        # Filter out hidden defaults — user can re-create those
        visible_matches = [
            e for e in existing
            if not (e.is_default and e.id in hidden_ids)
        ]
        if visible_matches:
            raise HTTPException(
                status_code=400,
                detail="Category with this name already exists"
            )

    category = ExpenseCategory(
        user_id=current_user.id,
        name=req.name,
        icon=req.icon,
        color=req.color,
        monthly_budget=req.budget,
        is_default=False
    )
    await category.insert()
    return category


@router.put("/{category_id}", status_code=status.HTTP_200_OK)
async def update_category(category_id: str, req: CategoryUpdate, current_user: User = Depends(get_current_user)) -> Any:
    category = await ExpenseCategory.get(category_id)
    if not category:
        raise HTTPException(status_code=404, detail="Category not found")
        
    if category.is_default or category.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="Cannot edit default or unauthorized categories")

    if req.name is not None:
        category.name = req.name
    if req.icon is not None:
        category.icon = req.icon
    if req.color is not None:
        category.color = req.color
    if req.budget is not None:
        category.monthly_budget = req.budget

    await category.save()
    return category


@router.delete("/{category_id}", status_code=status.HTTP_200_OK)
async def delete_category(category_id: str, current_user: User = Depends(get_current_user)) -> Any:
    category = await ExpenseCategory.get(category_id)
    if not category:
        raise HTTPException(status_code=404, detail="Category not found")
        
    if category.is_default:
        # Hide the default category instead of deleting
        exists = await HiddenCategory.find_one(
            HiddenCategory.user_id == current_user.id,
            HiddenCategory.category_id == category.id
        )
        if not exists:
            hidden = HiddenCategory(user_id=current_user.id, category_id=category.id)
            await hidden.insert()
        return {"message": "Default category hidden"}
        
    if category.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="Cannot delete unauthorized categories")

    other_cat = await ExpenseCategory.find_one(
        ExpenseCategory.name == "Other", 
        ExpenseCategory.is_default == True
    )
    
    if other_cat:
        await Expense.find(Expense.category_id == category.id).update(
            {"$set": {"category_id": other_cat.id}}
        )

    await category.delete()
    return {"message": "Category deleted and expenses reassigned"}


@router.put("/{category_id}/budget", status_code=status.HTTP_200_OK)
async def set_budget(category_id: str, req: BudgetSet, current_user: User = Depends(get_current_user)) -> Any:
    category = await ExpenseCategory.get(category_id)
    if not category or category.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Category not found")

    category.monthly_budget = req.budget
    await category.save()
    return category
