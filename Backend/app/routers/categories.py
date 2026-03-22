"""Categories router — CRUD, budget management."""
from fastapi import APIRouter

router = APIRouter()


@router.get("")
async def list_categories():
    """List all categories (default + custom)."""
    pass


@router.post("")
async def create_category():
    """Create custom category."""
    pass


@router.put("/{category_id}")
async def update_category(category_id: str):
    """Update category."""
    pass


@router.delete("/{category_id}")
async def delete_category(category_id: str):
    """Delete category (reassigns expenses to Other)."""
    pass


@router.put("/{category_id}/budget")
async def set_budget(category_id: str):
    """Set monthly budget for category."""
    pass
